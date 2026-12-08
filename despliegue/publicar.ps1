# Construye las 3 imagenes de Dojo OS (dojo-api, dojo-web, dojo-db) y las sube a Docker Hub.
# Ejecutar desde cualquier carpeta, con Docker Desktop abierto y "docker login" hecho.
#
#   .\despliegue\publicar.ps1 -Usuario mi_usuario                       # sube latest (amd64 + arm64)
#   .\despliegue\publicar.ps1 -Usuario mi_usuario -Version 1.0.0        # sube 1.0.0 y tambien latest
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
    $imagen = "$Usuario/dojo-$s"
    $etiquetas = @("-t", "${imagen}:$Version")
    if ($Version -ne "latest") { $etiquetas += @("-t", "${imagen}:latest") }

    Write-Host "== $imagen ($Version) ==" -ForegroundColor Cyan
    if ($SoloConstruir) {
        docker build -f "docker/$s/Dockerfile" @etiquetas .
    } else {
        docker buildx build --platform $Plataformas -f "docker/$s/Dockerfile" @etiquetas --push .
    }
    if ($LASTEXITCODE -ne 0) { throw "Fallo la imagen dojo-$s" }
}

Write-Host "Listo." -ForegroundColor Green
