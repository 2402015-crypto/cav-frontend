[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param([string]$CavHome = 'C:\Servicios\CAV')

$ErrorActionPreference = 'Stop'
$CavHome = [System.IO.Path]::GetFullPath($CavHome)
$services = @('CavBackendService', 'CavOcrService')
$firewallRuleName = 'CAV HTTPS 8443 (Local Subnet)'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Ejecuta remove-cav-services.ps1 en una consola elevada como administrador.'
}

foreach ($serviceName in $services) {
    $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
    if (-not $service) {
        continue
    }
    $wrapper = Join-Path $CavHome "$serviceName.exe"
    if (-not (Test-Path -LiteralPath $wrapper)) {
        throw "No se encontró el wrapper de ${serviceName}: $wrapper. No se modificó ese servicio."
    }
    if ($PSCmdlet.ShouldProcess($serviceName, 'Detener y desinstalar servicio Windows')) {
        if ($service.Status -ne 'Stopped') {
            Stop-Service -Name $serviceName
            $service.WaitForStatus('Stopped', [TimeSpan]::FromSeconds(90))
        }
        & $wrapper uninstall
        if ($LASTEXITCODE -ne 0) {
            throw "WinSW no pudo desinstalar $serviceName."
        }
    }
}

if ($PSCmdlet.ShouldProcess($firewallRuleName, 'Eliminar regla de firewall de CAV')) {
    Remove-NetFirewallRule -DisplayName $firewallRuleName -ErrorAction SilentlyContinue
}

Write-Host 'Servicios y regla de firewall eliminados. No se borraron el JAR, la base de datos, el keystore, el OCR, el .env.production ni los logs.'
