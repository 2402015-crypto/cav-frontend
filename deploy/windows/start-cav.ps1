[CmdletBinding()]
param([string]$CavHome = 'C:\Servicios\CAV')

$ErrorActionPreference = 'Stop'
$services = @('CavOcrService', 'CavBackendService')

foreach ($serviceName in $services) {
    $service = Get-Service -Name $serviceName -ErrorAction Stop
    if ($service.Status -ne 'Running') {
        Start-Service -Name $serviceName
        $service.WaitForStatus('Running', [TimeSpan]::FromSeconds(90))
    }
    Write-Host "$serviceName : $((Get-Service -Name $serviceName).Status)"
}

Write-Host "Servicios iniciados. Ejecuta $(Join-Path $PSScriptRoot 'check-cav.ps1') para validar OCR, MySQL, HTTPS, JWT y dashboard."
