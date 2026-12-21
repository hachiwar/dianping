param(
    [string]$BaseUrl = "http://localhost:8080"
)

$ErrorActionPreference = "Stop"
$startedAt = Get-Date
$actions = [System.Collections.Generic.List[object]]::new()
$failure = $null
$stopSucceeded = $false
$restartSucceeded = $false

try {
    docker compose stop backend-1
    if ($LASTEXITCODE -ne 0) { throw "Could not stop backend-1." }
    $stopSucceeded = $true

    $recovered = $false
    for ($attempt = 1; $attempt -le 20; $attempt++) {
        try {
            $response = Invoke-WebRequest -Uri "$BaseUrl/actuator/health" -TimeoutSec 3
            if ($response.StatusCode -eq 200) {
                $recovered = $true
                $actions.Add([pscustomobject]@{ event = "remaining_instance_health"; attempt = $attempt; httpStatus = $response.StatusCode })
                break
            }
        }
        catch {
            Start-Sleep -Seconds 2
        }
    }
    if (-not $recovered) { throw "Health endpoint did not recover through the remaining backend instance." }
}
catch {
    $failure = $_.Exception.Message
}
finally {
    if ($stopSucceeded) {
        docker compose start backend-1
        $restartSucceeded = $LASTEXITCODE -eq 0
    }
}

$report = [pscustomobject]@{
    scenario = "backend-instance-failover"
    classification = "controlled_fault_injection"
    startedAt = $startedAt.ToString("o")
    completedAt = (Get-Date).ToString("o")
    durationSeconds = [Math]::Round(((Get-Date) - $startedAt).TotalSeconds, 2)
    stoppedBackend1 = $stopSucceeded
    restartedBackend1 = $restartSucceeded
    actions = $actions
    failure = $failure
    result = if ($null -eq $failure -and $restartSucceeded) { "passed" } else { "failed" }
}
$reportPath = Join-Path (Get-Location) ("evidence\drills\backend-failover-{0}.json" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $reportPath) | Out-Null
$report | ConvertTo-Json -Depth 5 | Set-Content -Encoding utf8 $reportPath
$report | ConvertTo-Json -Depth 5
Write-Output "Drill evidence saved to $reportPath"
if (-not $restartSucceeded -and $stopSucceeded) { throw "Backend recovery failed. Run docker compose start backend-1 before continuing." }
if ($failure) { throw $failure }
