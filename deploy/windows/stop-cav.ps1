[CmdletBinding()]
param([string]$CavHome = 'C:\Servicios\CAV')

$ErrorActionPreference = 'Stop'
$services = @('CavBackendService', 'CavOcrService')

foreach ($serviceName in $services) {
    $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
    if (-not $service) {
        Write-Host "$serviceName no está instalado."
        continue
    }
    if ($service.Status -ne 'Stopped') {
        Stop-Service -Name $serviceName
        $service.WaitForStatus('Stopped', [TimeSpan]::FromSeconds(90))
    }
    Write-Host "$serviceName : Stopped"
}
