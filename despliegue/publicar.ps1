# Construye las 3 imagenes de Dojo OS (api, web, db) y las sube a Docker Hub.
#
# CAMBIO: las tres imagenes van en UN solo repositorio (USUARIO/dojo2026) y se distinguen por la etiqueta:
#   USUARIO/dojo2026:api_<version>   USUARIO/dojo2026:web_<version>   USUARIO/dojo2026:db_<version>
# Asi coincide con despliegue/docker-compose.yml y con DOJO_VERSION_API/WEB/DB del .env (antes subia a tres
# repositorios distintos, dojo-api/dojo-web/dojo-db, que el compose ya no usa).
# Ejecutar desde cualquier carpeta, con Docker Desktop abierto y "docker login" hecho.
#
#   .\despliegue\publicar.ps1 -Usuario mi_usuario                       # sube api_latest, web_latest, db_latest (amd64 + arm64)
#   .\despliegue\publicar.ps1 -Usuario mi_usuario -Version v1.0.0       # sube api_v1.0.0... y tambien api_latest...
#   .\despliegue\publicar.ps1 -Usuario mi_usuario -Plataformas linux/amd64   # solo PC/servidores Intel-AMD
#   .\despliegue\publicar.ps1 -Usuario local -SoloConstruir             # solo construye, no sube nada

param(
    [Parameter(Mandatory = $true)][string]$Usuario,
    [string]$Version = "latest",
    [string]$Plataformas = "linux/amd64,linux/arm64",
    [switch]$SoloConstruir
)

$ErrorActionPreference = "Stop"
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

$servicios = @("api", "web", "db")

if (-not $SoloConstruir) {
    # Para construir varias arquitecturas a la vez hace falta un builder docker-container
    $existe = docker buildx ls 2>$null | Select-String -SimpleMatch "dojo-builder"
    if (-not $existe) { docker buildx create --name dojo-builder --driver docker-container | Out-Null }
    docker buildx use dojo-builder
}

foreach ($s in $servicios) {
    $imagen = "$Usuario/dojo2026"
    $etiquetas = @("-t", "${imagen}:${s}_$Version")
    if ($Version -ne "latest") { $etiquetas += @("-t", "${imagen}:${s}_latest") }

    Write-Host "== ${imagen}:${s}_$Version ==" -ForegroundColor Cyan
    if ($SoloConstruir) {
        docker build -f "docker/$s/Dockerfile" @etiquetas .
    } else {
        docker buildx build --platform $Plataformas -f "docker/$s/Dockerfile" @etiquetas --push .
    }
    if ($LASTEXITCODE -ne 0) { throw "Fallo la imagen $s" }
}

Write-Host "Listo." -ForegroundColor Green
