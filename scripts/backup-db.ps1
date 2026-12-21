param(
    [ValidatePattern('^[A-Za-z][A-Za-z0-9_]{0,63}$')]
    [string]$Database = "dianping",
    [string]$OutputDirectory = ".\backups"
)

$ErrorActionPreference = "Stop"
if (-not $env:MYSQL_ROOT_PASSWORD) { throw "Set MYSQL_ROOT_PASSWORD before taking a backup." }

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupPath = Join-Path $OutputDirectory "$Database-$timestamp.sql"
$dump = docker compose exec -T -e MYSQL_PWD=$env:MYSQL_ROOT_PASSWORD -e BACKUP_DATABASE=$Database mysql sh -c 'exec mysqldump --single-transaction --routines --triggers -uroot "$BACKUP_DATABASE"'
if ($LASTEXITCODE -ne 0) { throw "mysqldump failed with exit code $LASTEXITCODE." }
[System.IO.File]::WriteAllText(([System.IO.Path]::GetFullPath($backupPath)), ($dump -join [Environment]::NewLine), [System.Text.UTF8Encoding]::new($false))
if ((Get-Item -LiteralPath $backupPath).Length -eq 0) { throw "Backup file is empty." }
Write-Output "Backup written to $((Resolve-Path -LiteralPath $backupPath).Path)"
