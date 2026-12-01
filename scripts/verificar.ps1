param([switch]$ProbarPersistencia)
$ErrorActionPreference = 'Stop'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
Set-Location (Split-Path $PSScriptRoot -Parent)
New-Item -ItemType Directory -Force -Path 'evidencias' | Out-Null

function Invoke-WpPhp([string]$Body) {
    $source = "<?php`nrequire '/var/www/html/wp-load.php';`n" + $Body
    $result = $source | docker compose exec -T wordpress php
    if ($LASTEXITCODE -ne 0) { throw 'Fallo la comprobacion PHP de WordPress.' }
    return ($result -join "`n")
}

function Get-Services {
    $lines = docker compose ps --format json
    if ($LASTEXITCODE -ne 0) { throw 'No se pudieron consultar los contenedores.' }
    $items = @($lines | ForEach-Object { $_ | ConvertFrom-Json })
    if ($items.Count -ne 2) { throw 'Se esperaban exactamente los servicios mysql y wordpress.' }
    foreach ($item in $items) {
        if ($item.State -ne 'running' -or $item.Health -ne 'healthy') {
            throw "Servicio no saludable: $($item.Service)"
        }
    }
    return @($items | Select-Object Service,ID,Image,State,Health)
}

docker compose config --quiet
if ($LASTEXITCODE -ne 0) { throw 'Configuracion Compose invalida.' }
$beforeServices = @(Get-Services)
$site = Invoke-WpPhp @'
if (!is_blog_installed()) { fwrite(STDERR, "Completa primero la instalacion de WordPress.\n"); exit(1); }
global $wp_version, $wpdb;
echo json_encode([
    'wordpress' => $wp_version,
    'php' => PHP_VERSION,
    'mysql' => $wpdb->get_var('SELECT VERSION()'),
    'sitio' => get_option('blogname'),
    'url' => home_url('/'),
    'tablas_wordpress' => count($wpdb->get_col('SHOW TABLES')),
    'entradas_publicadas' => (int) wp_count_posts()->publish,
    'host_mysql_resuelto' => gethostbyname('mysql')
], JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT);
'@ | ConvertFrom-Json
if ($site.tablas_wordpress -lt 12) { throw 'Faltan tablas de WordPress.' }
if ($site.host_mysql_resuelto -eq 'mysql') { throw 'No se resolvio el servicio mysql por DNS.' }

$persistence = [ordered]@{ ejecutada = $false }
if ($ProbarPersistencia) {
    $marker = [Guid]::NewGuid().ToString()
    $writePhp = @'
$marker = '__MARKER__';
update_option('practica_persistencia', $marker, false);
$uploads = wp_upload_dir();
if (!empty($uploads['error'])) { fwrite(STDERR, $uploads['error']); exit(1); }
$path = $uploads['basedir'] . '/prueba-persistencia.txt';
if (file_put_contents($path, $marker) === false) { exit(1); }
echo json_encode(['base_de_datos' => get_option('practica_persistencia'), 'archivo' => file_get_contents($path)]);
'@
    $beforeData = Invoke-WpPhp ($writePhp.Replace('__MARKER__', $marker)) | ConvertFrom-Json
    if ($beforeData.base_de_datos -ne $marker -or $beforeData.archivo -ne $marker) {
        throw 'No se pudo escribir el marcador inicial.'
    }
    Write-Host 'Recreando los dos contenedores y conservando sus volumenes...'
    docker compose up -d --force-recreate --wait --wait-timeout 240
    if ($LASTEXITCODE -ne 0) { throw 'No se pudieron recrear los contenedores.' }
    $afterServices = @(Get-Services)
    $afterData = Invoke-WpPhp @'
$uploads = wp_upload_dir();
echo json_encode(['base_de_datos' => get_option('practica_persistencia'), 'archivo' => file_get_contents($uploads['basedir'] . '/prueba-persistencia.txt')]);
'@ | ConvertFrom-Json
    if ($afterData.base_de_datos -ne $marker -or $afterData.archivo -ne $marker) {
        throw 'La prueba de persistencia fallo.'
    }
    foreach ($old in $beforeServices) {
        $new = $afterServices | Where-Object { $_.Service -eq $old.Service }
        if ($old.ID -eq $new.ID) { throw "No se recreo el contenedor $($old.Service)." }
    }
    $persistence = [ordered]@{
        ejecutada = $true
        marcador = $marker
        antes = $beforeData
        despues = $afterData
        contenedores_antes = $beforeServices
        contenedores_despues = $afterServices
        resultado = 'CORRECTO: ambos contenedores cambiaron de ID y se conservaron la opcion de MySQL y el archivo de WordPress.'
    }
}

$homeResponse = Invoke-WebRequest -Uri $site.url -UseBasicParsing -TimeoutSec 30
$loginResponse = Invoke-WebRequest -Uri ($site.url.TrimEnd('/') + '/wp-login.php') -UseBasicParsing -TimeoutSec 30
if ($homeResponse.StatusCode -ne 200 -or $loginResponse.StatusCode -ne 200) { throw 'La comprobacion HTTP fallo.' }
$result = [ordered]@{
    fecha = [DateTimeOffset]::UtcNow.ToOffset([TimeSpan]::FromHours(-5)).ToString('yyyy-MM-ddTHH:mm:sszzz')
    zona_horaria = 'America/Guayaquil'
    configuracion_compose = 'VALIDA'
    servicios = @(Get-Services)
    aplicacion = $site
    http = @{ inicio = [int]$homeResponse.StatusCode; acceso = [int]$loginResponse.StatusCode }
    persistencia = $persistence
}
$result | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath 'evidencias/verificacion.json' -Encoding utf8
docker compose ps | Set-Content -LiteralPath 'evidencias/estado-servicios.txt' -Encoding utf8
docker version --format 'Cliente: {{.Client.Version}}; Servidor: {{.Server.Version}}' | Set-Content -LiteralPath 'evidencias/versiones.txt' -Encoding utf8
docker compose version | Add-Content -LiteralPath 'evidencias/versiones.txt' -Encoding utf8
$site | ConvertTo-Json | Add-Content -LiteralPath 'evidencias/versiones.txt' -Encoding utf8
$network = docker network inspect practica-wordpress-mysql_wordpress_net | ConvertFrom-Json
$mounts = foreach ($service in @('mysql','wordpress')) {
    $id = docker compose ps -q $service
    $container = docker inspect $id | ConvertFrom-Json
    [ordered]@{ servicio = $service; montajes = @($container[0].Mounts | Select-Object Type,Name,Destination) }
}
[ordered]@{
    red = $network[0].Name
    controlador = $network[0].Driver
    contenedores = @($network[0].Containers.PSObject.Properties.Value | Select-Object Name,IPv4Address)
    volumenes = @($mounts)
} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath 'evidencias/red-volumenes.json' -Encoding utf8
docker image inspect mysql:8.4 wordpress:php8.3-apache --format '{{json .RepoTags}} {{json .RepoDigests}}' | Set-Content -LiteralPath 'evidencias/imagenes.txt' -Encoding utf8
$result | ConvertTo-Json -Depth 10
