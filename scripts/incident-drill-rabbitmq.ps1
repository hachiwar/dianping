param(
    [string]$BaseUrl = "http://localhost:8080",
    [int]$ObservationSeconds = 15
)

$ErrorActionPreference = "Stop"
$startedAt = Get-Date
$brokerStopped = $false
$brokerRestarted = $false
$healthSamples = [System.Collections.Generic.List[object]]::new()
$businessRead = $null
$failure = $null

try {
    docker compose stop rabbitmq
    if ($LASTEXITCODE -ne 0) { throw "Could not stop RabbitMQ." }
    $brokerStopped = $true

    $observationEnd = (Get-Date).AddSeconds($ObservationSeconds)
    while ((Get-Date) -lt $observationEnd) {
        $sampleTime = Get-Date
        try {
            $response = Invoke-WebRequest -Uri "$BaseUrl/actuator/health" -TimeoutSec 3
            $healthSamples.Add([pscustomobject]@{ time = $sampleTime.ToString("o"); status = $response.StatusCode })
        }
        catch {
            $statusCode = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
            $healthSamples.Add([pscustomobject]@{ time = $sampleTime.ToString("o"); status = $statusCode })
        }
        try {
            $businesses = Invoke-RestMethod -Uri "$BaseUrl/api/businesses" -TimeoutSec 3
            $businessRead = [pscustomobject]@{ status = 200; count = @($businesses).Count }
        }
        catch {
            $businessRead = [pscustomobject]@{ status = 0; count = 0; error = $_.Exception.Message }
        }
        Start-Sleep -Seconds 2
    }
}
catch {
    $failure = $_.Exception.Message
}
finally {
    if ($brokerStopped) {
        docker compose start rabbitmq
        $brokerRestarted = $LASTEXITCODE -eq 0
    }
}

$recovered = $false
if ($brokerRestarted) {
    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline) {
        try {
            $response = Invoke-WebRequest -Uri "$BaseUrl/actuator/health" -TimeoutSec 3
            if ($response.StatusCode -eq 200) { $recovered = $true; break }
        }
        catch { Start-Sleep -Seconds 3 }
    }
}
$report = [pscustomobject]@{
    scenario = "rabbitmq-outage-and-recovery"
    classification = "controlled_fault_injection"
    startedAt = $startedAt.ToString("o")
    completedAt = (Get-Date).ToString("o")
    observationSeconds = $ObservationSeconds
    brokerStopped = $brokerStopped
    brokerRestarted = $brokerRestarted
    applicationRecovered = $recovered
    healthSamples = $healthSamples
    businessReadDuringOutage = $businessRead
    failure = $failure
    result = if ($null -eq $failure -and $brokerRestarted -and $recovered) { "passed" } else { "failed" }
}
$reportPath = Join-Path (Get-Location) ("evidence\drills\rabbitmq-outage-{0}.json" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $reportPath) | Out-Null
$report | ConvertTo-Json -Depth 6 | Set-Content -Encoding utf8 $reportPath
$report | ConvertTo-Json -Depth 6
Write-Output "Drill evidence saved to $reportPath"
if (-not $brokerRestarted -and $brokerStopped) { throw "RabbitMQ recovery failed. Run docker compose start rabbitmq before continuing." }
if (-not $recovered) { throw "Application health did not recover after RabbitMQ restart." }
if ($failure) { throw $failure }
