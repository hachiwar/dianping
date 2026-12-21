param([switch]$Watch)

$ErrorActionPreference = "Stop"
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$composeArguments = @("compose", "-f", "docker-compose.yml", "-f", "docker-compose.tunnel.yml")

function Get-PublicUrl {
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        $containerId = & docker @composeArguments ps -q tunnel
        if ($LASTEXITCODE -ne 0 -or -not $containerId) { throw "Tunnel container is unavailable." }
        $startedAt = & docker inspect --format '{{.State.StartedAt}}' $containerId
        if ($LASTEXITCODE -ne 0) { throw "Cannot inspect tunnel start time." }
        $logs = & docker @composeArguments logs --since $startedAt --no-color tunnel 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { throw "Cannot read current tunnel logs." }
        $urls = [regex]::Matches($logs, 'https://[a-z0-9-]+\.trycloudflare\.com')
        if ($urls.Count -gt 0) {
            $candidate = $urls[$urls.Count - 1].Value
            try {
                $health = Invoke-RestMethod "$candidate/actuator/health" -TimeoutSec 10
                if ($health.status -eq "UP") { return $candidate }
            } catch { }
        }
        Start-Sleep -Seconds 2
    }
    throw "Current tunnel did not provide a healthy HTTPS endpoint."
}

function Sync-PublicEndpoint {
    $deploymentLock = [System.IO.File]::Open((Join-Path $projectRoot ".public-demo.lock"), "OpenOrCreate", "ReadWrite", "None")
    try {
        $publicUrl = Get-PublicUrl
        $environmentPath = Join-Path $projectRoot ".env"
        $environment = [System.IO.File]::ReadAllText($environmentPath)
        $originMatches = [regex]::Match($environment, '(?m)^PUBLIC_URL=([^\r\n]+)')
        if ($originMatches.Groups[1].Value -ne $publicUrl) {
            if ($originMatches.Success) {
                $environment = [regex]::Replace($environment, '(?m)^PUBLIC_URL=.*$', "PUBLIC_URL=$publicUrl")
            } else {
                $environment += "`nPUBLIC_URL=$publicUrl`n"
            }
            [System.IO.File]::WriteAllText($environmentPath, $environment, [System.Text.UTF8Encoding]::new($false))
        }
        # Compare actual running origins so interrupted updates are retried on the next pass.
        foreach ($service in @("backend-1", "backend-2")) {
            $origin = & docker @composeArguments exec -T $service printenv CORS_ALLOWED_ORIGINS
            if ($LASTEXITCODE -ne 0) { throw "Cannot inspect $service origin." }
            if ($origin -ne $publicUrl) {
                & docker @composeArguments up --no-deps -d --wait --wait-timeout 180 $service
                if ($LASTEXITCODE -ne 0) { throw "$service startup failed." }
            }
        }
        $health = Invoke-RestMethod "$publicUrl/actuator/health" -TimeoutSec 15
        if ($health.status -ne "UP") { throw "Public HTTPS health verification failed." }
        [System.IO.File]::WriteAllText((Join-Path $projectRoot "evidence/public-url.txt"), "$publicUrl`n", [System.Text.UTF8Encoding]::new($false))
        return $publicUrl
    } finally {
        $deploymentLock.Dispose()
    }
}

Push-Location $projectRoot
try {
    New-Item -ItemType Directory -Path "evidence" -Force | Out-Null
    if ($Watch) {
        try {
            $watchLock = [System.IO.File]::Open((Join-Path $projectRoot ".public-watch.lock"), "OpenOrCreate", "ReadWrite", "None")
        } catch { return }
        try {
            Set-Content -LiteralPath "evidence/public-watch.pid" -Value $PID
            while ($true) {
                try {
                    $null = Sync-PublicEndpoint
                } catch {
                    Add-Content -LiteralPath "evidence/public-watch.log" -Value "$(Get-Date -Format o) $($_.Exception.Message)"
                }
                Start-Sleep -Seconds 15
            }
        } finally {
            $watchLock.Dispose()
        }
    } else {
        & docker @composeArguments up --build -d --wait --wait-timeout 300
        if ($LASTEXITCODE -ne 0) { throw "Public demo startup failed." }
        $publicUrl = Sync-PublicEndpoint
        $shellPath = (Get-Process -Id $PID).Path
        $watchArguments = @("-NoProfile", "-File", ('"{0}"' -f $PSCommandPath), "-Watch")
        Start-Process -FilePath $shellPath -ArgumentList $watchArguments -WorkingDirectory $projectRoot -WindowStyle Hidden
        Write-Output "Public demo is available at $publicUrl"
    }
} finally {
    Pop-Location
}
