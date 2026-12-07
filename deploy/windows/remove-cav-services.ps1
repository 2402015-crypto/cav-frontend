[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param([string]$CavHome = 'C:\Servicios\CAV')

$ErrorActionPreference = 'Stop'
$CavHome = [System.IO.Path]::GetFullPath($CavHome)
$services = @('CavBackendService', 'CavOcrService')
$firewallRuleName = 'CAV HTTPS 8443 (Local Subnet)'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -and -not $WhatIfPreference) {
    throw 'Ejecuta remove-cav-services.ps1 en una consola elevada como administrador.'
}

foreach ($serviceName in $services) {
    $service = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
    if (-not $service) {
        continue
    }

    $wrapper = Join-Path $CavHome "$serviceName.exe"
    if ($PSCmdlet.ShouldProcess($serviceName, 'Detener y desinstalar servicio Windows')) {
        if ($service.State -ne 'Stopped') {
            Stop-Service -Name $serviceName -ErrorAction Stop
            $stopped = $false
            for ($attempt = 0; $attempt -lt 90; $attempt++) {
                Start-Sleep -Seconds 1
                $current = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
                if (-not $current -or $current.State -eq 'Stopped') {
                    $stopped = $true
                    break
                }
            }
            if (-not $stopped) {
                throw "El servicio $serviceName no se detuvo dentro de 90 segundos."
            }
        }

        if (Test-Path -LiteralPath $wrapper -PathType Leaf) {
            & $wrapper uninstall
            if ($LASTEXITCODE -ne 0) {
                throw "WinSW no pudo desinstalar $serviceName."
            }
            continue
        }

        $registeredExecutable = if ($service.PathName -match '^\s*"([^"]+)"') {
            $Matches[1]
        } else {
            ($service.PathName -split '\s+', 2)[0]
        }
        $expectedExecutable = [System.IO.Path]::GetFullPath($wrapper)
        $registeredExecutable = [System.IO.Path]::GetFullPath($registeredExecutable)
        if (-not [string]::Equals(
                $registeredExecutable,
                $expectedExecutable,
                [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "El servicio $serviceName apunta a otro ejecutable ($registeredExecutable). No se eliminó."
        }

        & "$env:SystemRoot\System32\sc.exe" delete $serviceName | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Windows no pudo eliminar el registro del servicio $serviceName."
        }

        $removed = $false
        for ($attempt = 0; $attempt -lt 15; $attempt++) {
            Start-Sleep -Seconds 1
            $remaining = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
            if (-not $remaining) {
                $removed = $true
                break
            }
        }
        if (-not $removed) {
            throw "Windows marco $serviceName para eliminarse, pero aun mantiene abierto su registro. Cierra las consolas de administracion de servicios y vuelve a ejecutar este script."
        }

        Write-Host "Se elimino el registro huerfano de $serviceName; el wrapper WinSW ya no estaba presente."
    }
}

if ($PSCmdlet.ShouldProcess($firewallRuleName, 'Eliminar regla de firewall de CAV')) {
    Remove-NetFirewallRule -DisplayName $firewallRuleName -ErrorAction SilentlyContinue
}

if ($WhatIfPreference) {
    Write-Host 'Vista previa completada. No se modificaron servicios ni reglas de firewall.'
} else {
    Write-Host 'Servicios y regla de firewall eliminados. No se borraron el JAR, la base de datos, el keystore, el OCR, el .env.production ni los logs.'
}
