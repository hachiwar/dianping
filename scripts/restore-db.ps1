param(
    [Parameter(Mandatory = $true)]
    [string]$BackupFile,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z][A-Za-z0-9_]{0,63}$')]
    [string]$Database
)

$ErrorActionPreference = "Stop"
if (-not $env:MYSQL_ROOT_PASSWORD) { throw "Set MYSQL_ROOT_PASSWORD before restoring a backup." }
$resolvedBackup = (Resolve-Path -LiteralPath $BackupFile).Path
$config = docker compose config --format json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) { throw "Cannot read Compose configuration." }
$activeDatabase = $config.services.mysql.environment.MYSQL_DATABASE
if ($Database -eq $activeDatabase) { throw "Choose a new restore database. Active database is $activeDatabase." }
$existing = docker compose exec -T -e MYSQL_PWD=$env:MYSQL_ROOT_PASSWORD mysql mysql -uroot --batch --skip-column-names -e "SELECT SCHEMA_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$Database'"
if ($LASTEXITCODE -ne 0) { throw "Cannot inspect restore target." }
if ($existing) { throw "Restore target $Database already exists. Choose a new database." }
# Dumps created by backup-db.ps1 never select a database. Reject SQL that could escape this target.
$sql = [System.IO.File]::ReadAllText($resolvedBackup)
if ($sql -match '(?im)^\s*(USE\s|CREATE\s+DATABASE\s|DROP\s+DATABASE\s)') {
    throw "Backup contains database selection or database DDL. Use backup-db.ps1 output."
}
docker compose exec -T -e MYSQL_PWD=$env:MYSQL_ROOT_PASSWORD mysql mysql -uroot -e "CREATE DATABASE $Database CHARACTER SET utf8mb4"
if ($LASTEXITCODE -ne 0) { throw "Cannot create restore target." }
# Copy bytes through Docker to avoid shell-pipeline encoding changes on Windows.
$containerFile = "/tmp/restore-$([guid]::NewGuid().ToString('N')).sql"
try {
    docker compose cp $resolvedBackup "mysql:$containerFile"
    if ($LASTEXITCODE -ne 0) { throw "Cannot copy backup." }
    docker compose exec -T -e MYSQL_PWD=$env:MYSQL_ROOT_PASSWORD -e RESTORE_DATABASE=$Database -e RESTORE_FILE=$containerFile mysql sh -c 'exec mysql -uroot "$RESTORE_DATABASE" < "$RESTORE_FILE"'
    if ($LASTEXITCODE -ne 0) { throw "Restore failed. Partial database $Database is retained for inspection." }
    $verification = @"
SELECT 'orders', COUNT(*) FROM orders;
SELECT 'coupons', COUNT(*) FROM coupon;
SELECT 'outbox', COUNT(*) FROM outbox_event;
SELECT 'processed_messages', COUNT(*) FROM processed_message;
SELECT 'orphan_orders', COUNT(*) FROM orders o LEFT JOIN user u ON u.id=o.user_id LEFT JOIN packages p ON p.id=o.package_id WHERE u.id IS NULL OR p.id IS NULL;
SELECT 'orphan_notifications', COUNT(*) FROM order_notification n LEFT JOIN orders o ON o.id=n.order_id WHERE o.id IS NULL;
SELECT 'orphan_outbox', COUNT(*) FROM outbox_event e LEFT JOIN orders o ON o.id=e.business_id WHERE e.event_type='OrderCreated' AND o.id IS NULL;
SELECT 'negative_coupon_amount', COUNT(*) FROM coupon WHERE coupon_amount < 0;
SELECT 'negative_stock', COUNT(*) FROM packages WHERE stock < 0;
"@
    $checks = docker compose exec -T -e MYSQL_PWD=$env:MYSQL_ROOT_PASSWORD mysql mysql -uroot --batch --skip-column-names $Database -e $verification
    if ($LASTEXITCODE -ne 0) { throw "Restore validation query failed. Target remains isolated." }
    $checks | Write-Output
    $failed = $checks | Where-Object { $_ -match '^(orphan_|negative_)' -and ($_ -split "`t")[-1] -ne '0' }
    if ($failed) { throw "Restore consistency validation failed. Target remains isolated." }
    Write-Output "Restore verified in $Database. Active application database is $activeDatabase."
} finally {
    docker compose exec -T -e RESTORE_FILE=$containerFile mysql sh -c 'rm -f -- "$RESTORE_FILE"' | Out-Null
}
