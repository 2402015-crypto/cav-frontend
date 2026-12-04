[CmdletBinding()]
param([string]$CavHome = 'C:\Servicios\CAV')

$ErrorActionPreference = 'Stop'
$scriptDirectory = $PSScriptRoot
& (Join-Path $scriptDirectory 'stop-cav.ps1') -CavHome $CavHome
if (-not $?) {
    throw 'No fue posible detener los servicios CAV.'
}
& (Join-Path $scriptDirectory 'start-cav.ps1') -CavHome $CavHome
if (-not $?) {
    throw 'No fue posible iniciar los servicios CAV.'
}
