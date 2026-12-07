[CmdletBinding()]
param(
    [string]$CavHome = 'C:\Servicios\CAV',
    [string]$MySqlServiceName
)

$ErrorActionPreference = 'Stop'
$ServiceIds = @('CavOcrService', 'CavBackendService')
$FirewallRuleName = 'CAV HTTPS 8443 (Local Subnet)'
$WinSwVersion = '2.14.2'
$WinSwSha256 = '77bc980a0ad882ada588d7682ad4281fcdf4a540e6dd599e35d3a28d1f622448'
$WinSwUrl = "https://github.com/winsw/winsw/releases/download/v$WinSwVersion/WinSW-x64.exe"

function Assert-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Ejecuta install-cav-services.ps1 en una consola elevada como administrador.'
    }
}

function Read-EnvironmentFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    $values = [ordered]@{}
    foreach ($line in Get-Content -LiteralPath $Path) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#')) {
            continue
        }
        $separator = $trimmed.IndexOf('=')
        if ($separator -lt 1) {
            continue
        }
        $key = $trimmed.Substring(0, $separator).Trim()
        $value = $trimmed.Substring($separator + 1).Trim()
        if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) {
            $value = $value.Substring(1, $value.Length - 2)
        }
        $values[$key] = $value
    }
    return $values
}

function Add-XmlTextElement {
    param(
        [Parameter(Mandatory = $true)][System.Xml.XmlDocument]$Document,
        [Parameter(Mandatory = $true)][System.Xml.XmlElement]$Parent,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Value
    )
    $element = $Document.CreateElement($Name)
    $element.InnerText = $Value
    [void]$Parent.AppendChild($element)
    return $element
}

function Protect-SecretFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    $acl = Get-Acl -LiteralPath $Path
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($rule in @($acl.Access)) {
        [void]$acl.RemoveAccessRuleAll($rule)
    }
    $inheritance = [System.Security.AccessControl.InheritanceFlags]::None
    $propagation = [System.Security.AccessControl.PropagationFlags]::None
    $allow = [System.Security.AccessControl.AccessControlType]::Allow
    foreach ($sidValue in @('S-1-5-18', 'S-1-5-32-544')) {
        $sid = New-Object System.Security.Principal.SecurityIdentifier($sidValue)
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $sid,
            [System.Security.AccessControl.FileSystemRights]::FullControl,
            $inheritance,
            $propagation,
            $allow
        )
        $acl.AddAccessRule($rule)
    }
    Set-Acl -LiteralPath $Path -AclObject $acl
}

function Save-ServiceConfiguration {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Id,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Description,
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string]$Arguments,
        [Parameter(Mandatory = $true)][string]$WorkingDirectory,
        [string[]]$Dependencies = @(),
        [System.Collections.IDictionary]$Environment = @{}
    )

    $document = New-Object System.Xml.XmlDocument
    $declaration = $document.CreateXmlDeclaration('1.0', 'utf-8', $null)
    [void]$document.AppendChild($declaration)
    $service = $document.CreateElement('service')
    [void]$document.AppendChild($service)
    [void](Add-XmlTextElement $document $service 'id' $Id)
    [void](Add-XmlTextElement $document $service 'name' $Name)
    [void](Add-XmlTextElement $document $service 'description' $Description)
    [void](Add-XmlTextElement $document $service 'executable' $Executable)
    [void](Add-XmlTextElement $document $service 'arguments' $Arguments)
    [void](Add-XmlTextElement $document $service 'workingdirectory' $WorkingDirectory)
    [void](Add-XmlTextElement $document $service 'startmode' 'Automatic')
    [void](Add-XmlTextElement $document $service 'stoptimeout' '60 sec')
    [void](Add-XmlTextElement $document $service 'logpath' (Join-Path $CavHome "logs\$Id"))
    $log = $document.CreateElement('log')
    $log.SetAttribute('mode', 'reset')
    [void]$service.AppendChild($log)

    foreach ($dependency in $Dependencies) {
        [void](Add-XmlTextElement $document $service 'depend' $dependency)
    }
    foreach ($key in $Environment.Keys) {
        $environmentElement = $document.CreateElement('env')
        $environmentElement.SetAttribute('name', [string]$key)
        $environmentElement.SetAttribute('value', [string]$Environment[$key])
        [void]$service.AppendChild($environmentElement)
    }

    $onFailure = $document.CreateElement('onfailure')
    $onFailure.SetAttribute('action', 'restart')
    $onFailure.SetAttribute('delay', '10 sec')
    [void]$service.AppendChild($onFailure)
    $document.Save($Path)
    Protect-SecretFile -Path $Path
}

Assert-Administrator
$CavHome = [System.IO.Path]::GetFullPath($CavHome)
$envFile = Join-Path $CavHome '.env.production'
$jarPath = Join-Path $CavHome 'cav.jar'
$ocrRoot = Join-Path $CavHome 'ocr-service'
$requirementsPath = Join-Path $ocrRoot 'requirements_python.txt'
$ocrAppPath = Join-Path $ocrRoot 'app.py'
$pythonEnvironment = Join-Path $ocrRoot '.venv'
$pythonPath = Join-Path $pythonEnvironment 'Scripts\python.exe'
$keystorePath = Join-Path $CavHome 'cav-keystore.p12'

foreach ($requiredPath in @($jarPath, $ocrAppPath, $requirementsPath, $keystorePath, $envFile)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Falta el archivo requerido para instalar CAV: $requiredPath"
    }
}

$settings = Read-EnvironmentFile -Path $envFile
foreach ($requiredKey in @(
    'SPRING_PROFILES_ACTIVE', 'DB_URL', 'DB_USERNAME', 'DB_PASSWORD', 'JWT_SECRET',
    'SERVER_SSL_ENABLED', 'SERVER_SSL_KEY_STORE', 'SERVER_SSL_KEY_STORE_PASSWORD', 'SERVER_SSL_KEY_ALIAS',
    'OCR_BASE_URL', 'SERVER_PORT'
)) {
    if (-not $settings.Contains($requiredKey)) {
        throw "Falta la variable $requiredKey en $envFile."
    }
}
if ($settings.SPRING_PROFILES_ACTIVE -ne 'prod' -or $settings.SERVER_SSL_ENABLED -ne 'true') {
    throw 'La configuración de servicios debe usar SPRING_PROFILES_ACTIVE=prod y SERVER_SSL_ENABLED=true.'
}
if ($settings.DB_URL -ne 'jdbc:mysql://127.0.0.1:3307/cav') {
    throw 'DB_URL debe apuntar a la base local jdbc:mysql://127.0.0.1:3307/cav.'
}
if ([string]::IsNullOrWhiteSpace($settings.DB_USERNAME) -or $settings.DB_USERNAME -eq 'root') {
    throw 'Configura DB_USERNAME con una cuenta MySQL exclusiva para CAV; no uses root.'
}
if ([string]::IsNullOrWhiteSpace($settings.DB_PASSWORD) -or
    $settings.DB_PASSWORD -match '(?i)replace_with|change_me|placeholder' -or
    $settings.DB_PASSWORD.Length -lt 32) {
    throw 'Configura DB_PASSWORD localmente con una clave aleatoria de al menos 32 caracteres; no uses el valor de ejemplo.'
}
if ($settings.OCR_BASE_URL -ne 'http://127.0.0.1:5000') {
    throw 'OCR_BASE_URL debe apuntar a http://127.0.0.1:5000 para el OCR local.'
}
$configuredKeystore = [string]$settings.SERVER_SSL_KEY_STORE
if ($configuredKeystore.StartsWith('file:')) {
    $configuredKeystore = $configuredKeystore.Substring(5)
}
$configuredKeystore = [System.IO.Path]::GetFullPath($configuredKeystore.Replace('/', '\'))
if ($configuredKeystore -ne [System.IO.Path]::GetFullPath($keystorePath)) {
    throw "SERVER_SSL_KEY_STORE debe apuntar al keystore de CAV_HOME: $keystorePath"
}
if ($settings.SERVER_SSL_KEY_ALIAS -ne 'cav') {
    throw 'SERVER_SSL_KEY_ALIAS debe ser cav.'
}

$jwtKeyBytes = $null
try {
    $jwtKeyBytes = [Convert]::FromBase64String($settings.JWT_SECRET)
} catch {
    throw 'JWT_SECRET debe ser una clave Base64 válida para esta instalación.'
}
if ($jwtKeyBytes.Length -lt 32) {
    throw 'JWT_SECRET debe decodificar al menos 32 bytes.'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($jarPath)
try {
    if (-not $zip.GetEntry('BOOT-INF/classes/static/index.html')) {
        throw 'cav.jar no incluye BOOT-INF/classes/static/index.html. Vuelve a compilar el frontend y el JAR.'
    }
} finally {
    $zip.Dispose()
}

$javaHome = $env:JAVA_HOME
if (-not $javaHome -or -not (Test-Path (Join-Path $javaHome 'bin\java.exe'))) {
    $javaCommand = Get-Command java.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $javaCommand) {
        throw 'Instala un runtime Java 21 y define JAVA_HOME antes de registrar el servicio.'
    }
    $javaHome = Split-Path -Parent (Split-Path -Parent $javaCommand.Source)
}
$javaExecutable = Join-Path $javaHome 'bin\java.exe'
$javaVersion = (& $javaExecutable --version 2>&1 | Select-Object -First 1)
if ($javaVersion -notmatch '\b21\b') {
    throw "CAV requiere Java 21. Java detectado: $javaVersion"
}

$keytool = Join-Path $javaHome 'bin\keytool.exe'
if (Test-Path -LiteralPath $keytool) {
    & $keytool -list -keystore $keystorePath -storetype PKCS12 -storepass $settings.SERVER_SSL_KEY_STORE_PASSWORD -alias $settings.SERVER_SSL_KEY_ALIAS *> $null
    if ($LASTEXITCODE -ne 0) {
        throw 'No se pudo abrir el PKCS12 con la contraseña configurada o no existe el alias cav.'
    }
}

$mysqlServices = @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^MySQL' })
if ($MySqlServiceName) {
    $mysqlService = Get-Service -Name $MySqlServiceName -ErrorAction Stop
} elseif ($mysqlServices.Count -eq 1) {
    $mysqlService = $mysqlServices[0]
} elseif ($mysqlServices.Count -gt 1) {
    throw "Hay más de un servicio MySQL. Indica el nombre con -MySqlServiceName: $($mysqlServices.Name -join ', ')."
} else {
    throw 'No se detectó un servicio MySQL local. Instala MySQL Server, inicia su servicio y vuelve a ejecutar este instalador.'
}

Set-Service -Name $mysqlService.Name -StartupType Automatic
if ($mysqlService.Status -ne 'Running') {
    Start-Service -Name $mysqlService.Name
    (Get-Service -Name $mysqlService.Name).WaitForStatus('Running', [TimeSpan]::FromSeconds(90))
}
$tcp = New-Object System.Net.Sockets.TcpClient
try {
    $connect = $tcp.BeginConnect('127.0.0.1', 3307, $null, $null)
    if (-not $connect.AsyncWaitHandle.WaitOne(10000)) {
        throw 'MySQL no está escuchando en 127.0.0.1:3307.'
    }
    $tcp.EndConnect($connect)
} catch {
    throw "No se pudo conectar al puerto local de MySQL 3307: $($_.Exception.Message)"
} finally {
    $tcp.Dispose()
}

if (-not (Test-Path -LiteralPath $pythonPath)) {
    $pythonLauncher = Get-Command py.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pythonLauncher) {
        throw 'Instala Python 3.11 o posterior (x64) y su Python Launcher antes de instalar el OCR.'
    }
    $pythonVersion = (& $pythonLauncher.Source -3 -c 'import sys; print(sys.version_info.major, sys.version_info.minor)' 2>&1)
    if ($LASTEXITCODE -ne 0 -or $pythonVersion -notmatch '^3\s+(1[1-9]|[2-9]\d)$') {
        throw "Se requiere Python 3.11 o posterior. Versión detectada: $pythonVersion"
    }
    & $pythonLauncher.Source -3 -m venv $pythonEnvironment
    if ($LASTEXITCODE -ne 0) {
        throw 'No se pudo crear el entorno virtual Python para OCR.'
    }
}
& $pythonPath -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) {
    throw 'No se pudo actualizar pip dentro del entorno OCR.'
}
& $pythonPath -m pip install --requirement $requirementsPath
if ($LASTEXITCODE -ne 0) {
    throw 'No se pudieron instalar las dependencias de requirements_python.txt.'
}
& $pythonPath -m pip check
if ($LASTEXITCODE -ne 0) {
    throw 'El entorno Python tiene dependencias incompatibles.'
}

$winSwPath = Join-Path $CavHome 'WinSW-x64.exe'
if (-not (Test-Path -LiteralPath $winSwPath)) {
    $temporaryWinSw = Join-Path ([System.IO.Path]::GetTempPath()) "WinSW-x64-$WinSwVersion.exe"
    Invoke-WebRequest -Uri $WinSwUrl -OutFile $temporaryWinSw -UseBasicParsing
    $actualHash = (Get-FileHash -LiteralPath $temporaryWinSw -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $WinSwSha256) {
        Remove-Item -LiteralPath $temporaryWinSw -Force
        throw 'La verificación SHA-256 de WinSW falló; no se instalarán servicios.'
    }
    Move-Item -LiteralPath $temporaryWinSw -Destination $winSwPath
}

$existing = @(Get-Service -Name $ServiceIds -ErrorAction SilentlyContinue)
if ($existing.Count -gt 0) {
    throw "Ya existen servicios CAV: $($existing.Name -join ', '). Ejecuta .\remove-cav-services.ps1 en una consola elevada; el script también elimina registros huérfanos si faltan los ejecutables WinSW."
}

New-Item -ItemType Directory -Force -Path (Join-Path $CavHome 'logs\CavOcrService'), (Join-Path $CavHome 'logs\CavBackendService') | Out-Null
Protect-SecretFile -Path $envFile
$serviceEnvironment = [ordered]@{}
foreach ($key in $settings.Keys) {
    $serviceEnvironment[$key] = [string]$settings[$key]
}
$serviceEnvironment.SPRING_PROFILES_ACTIVE = 'prod'

$ocrWrapper = Join-Path $CavHome 'CavOcrService.exe'
$backendWrapper = Join-Path $CavHome 'CavBackendService.exe'
Copy-Item -LiteralPath $winSwPath -Destination $ocrWrapper -Force
Copy-Item -LiteralPath $winSwPath -Destination $backendWrapper -Force
$ocrConfigPath = Join-Path $CavHome 'CavOcrService.xml'
$backendConfigPath = Join-Path $CavHome 'CavBackendService.xml'

Save-ServiceConfiguration `
    -Path $ocrConfigPath `
    -Id 'CavOcrService' `
    -Name 'CAV OCR FastALPR' `
    -Description 'Servicio local FastALPR para reconocimiento de placas CAV.' `
    -Executable $pythonPath `
    -Arguments '-m uvicorn app:app --host 127.0.0.1 --port 5000 --workers 1' `
    -WorkingDirectory $ocrRoot

Save-ServiceConfiguration `
    -Path $backendConfigPath `
    -Id 'CavBackendService' `
    -Name 'CAV Backend Spring Boot' `
    -Description 'Backend Spring Boot y frontend integrado CAV con perfil productivo.' `
    -Executable $javaExecutable `
    -Arguments "-jar `"$jarPath`" --spring.profiles.active=prod" `
    -WorkingDirectory $CavHome `
    -Dependencies @($mysqlService.Name) `
    -Environment $serviceEnvironment
Protect-SecretFile -Path $ocrConfigPath
Protect-SecretFile -Path $backendConfigPath

$installed = [System.Collections.Generic.List[string]]::new()
$firewallCreated = $false
try {
    & $ocrWrapper install
    if ($LASTEXITCODE -ne 0) {
        throw 'WinSW no pudo instalar el servicio OCR.'
    }
    $installed.Add('CavOcrService')
    & $backendWrapper install
    if ($LASTEXITCODE -ne 0) {
        throw 'WinSW no pudo instalar el servicio Spring Boot.'
    }
    $installed.Add('CavBackendService')

    if (-not (Get-NetFirewallRule -DisplayName $FirewallRuleName -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule `
            -DisplayName $FirewallRuleName `
            -Direction Inbound `
            -Action Allow `
            -Protocol TCP `
            -LocalPort ([int]$settings.SERVER_PORT) `
            -Profile Domain, Private `
            -RemoteAddress LocalSubnet | Out-Null
        $firewallCreated = $true
    }

    Start-Service -Name 'CavOcrService'
    (Get-Service -Name 'CavOcrService').WaitForStatus('Running', [TimeSpan]::FromSeconds(60))
    Start-Service -Name 'CavBackendService'
    (Get-Service -Name 'CavBackendService').WaitForStatus('Running', [TimeSpan]::FromSeconds(90))
} catch {
    foreach ($serviceId in $installed) {
        $wrapperPath = Join-Path $CavHome "$serviceId.exe"
        if (Get-Service -Name $serviceId -ErrorAction SilentlyContinue) {
            & $wrapperPath stop *> $null
            & $wrapperPath uninstall *> $null
        }
    }
    if ($firewallCreated) {
        Remove-NetFirewallRule -DisplayName $FirewallRuleName -ErrorAction SilentlyContinue
    }
    throw
}

Write-Host 'Servicios CAV registrados e iniciados como Automatic.'
Write-Host "OCR: https://127.0.0.1:$($settings.SERVER_PORT) (backend) y http://127.0.0.1:5000/health."
Write-Host "Logs: $(Join-Path $CavHome 'logs')"
