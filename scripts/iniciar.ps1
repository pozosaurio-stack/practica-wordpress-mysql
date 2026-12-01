param([ValidateRange(1024,65535)][int]$Puerto = 8080)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

function New-LocalSecret {
    $bytes = New-Object byte[] 24
    $generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $generator.GetBytes($bytes) } finally { $generator.Dispose() }
    return [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath '.env')) {
    @(
        'MYSQL_DATABASE=wordpress'
        'MYSQL_USER=wordpress'
        ('MYSQL_PASSWORD=' + (New-LocalSecret))
        ('MYSQL_ROOT_PASSWORD=' + (New-LocalSecret))
        ('WORDPRESS_PORT=' + $Puerto)
    ) | Set-Content -LiteralPath '.env' -Encoding ascii
    Write-Host 'Se generaron credenciales locales en .env (excluido de Git).'
}

docker compose config --quiet
if ($LASTEXITCODE -ne 0) { throw 'La configuracion de Compose no es valida.' }
docker compose up -d --wait --wait-timeout 240
if ($LASTEXITCODE -ne 0) { throw 'No se pudo iniciar la practica. Consulta docker compose logs.' }
docker compose ps
$configuredPort = ((Get-Content -LiteralPath '.env' | Where-Object { $_ -match '^WORDPRESS_PORT=' }) -split '=',2)[1]
if (-not $configuredPort) { $configuredPort = '8080' }
Write-Host "Abre http://localhost:$configuredPort para completar la instalacion de WordPress."
