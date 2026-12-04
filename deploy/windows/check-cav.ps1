[CmdletBinding()]
param(
    [string]$CavHome = 'C:\Servicios\CAV',
    [string]$BaseUrl,
    [string]$Username,
    [System.Security.SecureString]$Password
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8
[Console]::InputEncoding = $utf8
$OutputEncoding = $utf8
$CavHome = [System.IO.Path]::GetFullPath($CavHome)
$envFile = Join-Path $CavHome '.env.production'
$results = [System.Collections.Generic.List[object]]::new()

function ConvertTo-ConsoleSafeText {
    param([string]$Text)
    $normalized = $Text.Normalize([System.Text.NormalizationForm]::FormD)
    $builder = New-Object System.Text.StringBuilder
    foreach ($character in $normalized.ToCharArray()) {
        if ([Globalization.CharUnicodeInfo]::GetUnicodeCategory($character) -ne [Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$builder.Append($character)
        }
    }
    return ($builder.ToString() -replace '[^\x00-\x7F]', '?')
}

function Add-Check {
    param([string]$Name, [bool]$Passed, [string]$Message)
    $asciiName = ConvertTo-ConsoleSafeText $Name
    $asciiMessage = ConvertTo-ConsoleSafeText $Message
    $script:results.Add([pscustomobject]@{ Check = $asciiName; Passed = $Passed; Message = $asciiMessage })
}

function Show-CheckResults {
    $results | Format-Table -Property `
        @{ Label = 'Check'; Expression = { $_.Check }; Width = 24 },
        @{ Label = 'Passed'; Expression = { $_.Passed }; Width = 8 },
        @{ Label = 'Message'; Expression = { $_.Message }; Width = 68 } -Wrap
}

function Read-EnvironmentFile {
    param([string]$Path)
    $values = @{}
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "No se encontro $Path"
    }
    foreach ($line in Get-Content -LiteralPath $Path) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#')) { continue }
        $separator = $trimmed.IndexOf('=')
        if ($separator -lt 1) { continue }
        $key = $trimmed.Substring(0, $separator).Trim()
        $value = $trimmed.Substring($separator + 1).Trim()
        if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) {
            $value = $value.Substring(1, $value.Length - 2)
        }
        $values[$key] = $value
    }
    return $values
}

try {
    $settings = Read-EnvironmentFile $envFile
    if (-not $BaseUrl) {
        $BaseUrl = "https://localhost:$($settings.SERVER_PORT)"
    }
    $BaseUrl = $BaseUrl.TrimEnd('/')
    Add-Check 'Configuracion prod' ($settings.SPRING_PROFILES_ACTIVE -eq 'prod' -and $settings.SERVER_SSL_ENABLED -eq 'true') "Perfil prod y HTTPS habilitado en $envFile"
} catch {
    Add-Check 'Configuracion prod' $false $_.Exception.Message
    Show-CheckResults
    exit 1
}

try {
    $jwtBytes = [Convert]::FromBase64String($settings.JWT_SECRET)
    Add-Check 'JWT_SECRET' ($jwtBytes.Length -ge 32) "Clave Base64 valida; $($jwtBytes.Length) bytes decodificados."
} catch {
    Add-Check 'JWT_SECRET' $false 'JWT_SECRET no es Base64 valido.'
}

try {
    $backendConfigPath = Join-Path $CavHome 'CavBackendService.xml'
    if (-not (Test-Path -LiteralPath $backendConfigPath)) {
        throw 'No se encontro CavBackendService.xml.'
    }
    [xml]$backendConfig = Get-Content -Raw -LiteralPath $backendConfigPath
    $serviceEnvironment = @{}
    foreach ($entry in $backendConfig.service.env) {
        $serviceEnvironment[[string]$entry.name] = [string]$entry.value
    }
    $databaseKeys = @('DB_URL', 'DB_USERNAME', 'DB_PASSWORD')
    $databaseConfigMatches = @($databaseKeys | Where-Object {
        -not $serviceEnvironment.ContainsKey($_) -or $serviceEnvironment[$_] -cne [string]$settings[$_]
    }).Count -eq 0
    $databaseCredentialsSafe = $settings.DB_USERNAME -and
        $settings.DB_USERNAME -ne 'root' -and
        $settings.DB_PASSWORD.Length -ge 32
    Add-Check 'MySQL service config' ($databaseConfigMatches -and $databaseCredentialsSafe) `
        'La cuenta de aplicacion esta configurada y DB_URL/DB_USERNAME/DB_PASSWORD coinciden con el XML; no se muestran secretos.'
} catch {
    Add-Check 'MySQL service config' $false $_.Exception.Message
}

try {
    $keystore = Join-Path $CavHome 'cav-keystore.p12'
    if (-not (Test-Path -LiteralPath $keystore)) {
        throw "No se encontro el keystore $keystore."
    }
    Add-Check 'Keystore' $true 'Archivo PKCS12 presente; el servicio tambien valida contrasena, alias y vigencia al arrancar.'
} catch {
    Add-Check 'Keystore' $false $_.Exception.Message
}

foreach ($serviceName in @('CavOcrService', 'CavBackendService')) {
    try {
        $service = Get-Service -Name $serviceName -ErrorAction Stop
        Add-Check $serviceName ($service.Status -eq 'Running') "Estado: $($service.Status)"
    } catch {
        Add-Check $serviceName $false "Servicio no instalado: $serviceName"
    }
}

try {
    $ocrBaseUrl = $settings.OCR_BASE_URL.TrimEnd('/')
    $ocrHealth = Invoke-RestMethod -Uri "$ocrBaseUrl/health" -Method Get -TimeoutSec 10
    Add-Check 'OCR /health' ($ocrHealth.status -eq 'ok') "Respuesta: $($ocrHealth.status)"
} catch {
    Add-Check 'OCR /health' $false $_.Exception.Message
}

$backendPort = [int]$settings.SERVER_PORT
$backendPortListening = $null -ne (Get-NetTCPConnection -LocalPort $backendPort -State Listen -ErrorAction SilentlyContinue)
Add-Check 'Puerto backend' $backendPortListening "Listener TCP local en el puerto $backendPort."

if ($backendPortListening) {
    $httpsReachable = $false
    try {
        $health = Invoke-RestMethod -Uri "$BaseUrl/actuator/health" -Method Get -TimeoutSec 15
        $httpsReachable = $true
        Add-Check 'HTTPS y MySQL' ($health.status -eq 'UP') "Actuator health: $($health.status). TLS se valida con la confianza normal del sistema."
    } catch {
        Add-Check 'HTTPS y MySQL' $false "No se pudo validar HTTPS/health. No se omite validacion TLS: $($_.Exception.Message)"
    }

    try {
        $page = Invoke-WebRequest -Uri "$BaseUrl/" -Method Get -TimeoutSec 15 -UseBasicParsing
        $hasAppRoot = $page.Content -match '<div id="app"\s*>'
        Add-Check 'Frontend dentro del JAR' ($page.StatusCode -eq 200 -and $hasAppRoot) "HTTP $($page.StatusCode); root Vue #app=$hasAppRoot"
    } catch {
        Add-Check 'Frontend dentro del JAR' $false $_.Exception.Message
    }

    if ($httpsReachable) {
        if (-not $Username) {
            $Username = Read-Host 'Usuario administrador CAV para probar JWT y dashboard'
        }
        if (-not $Password) {
            $Password = Read-Host 'Contrasena del usuario' -AsSecureString
        }

        $plainPassword = $null
        $passwordPointer = [IntPtr]::Zero
        try {
            $passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
            $plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
            $loginBody = @{ usuario = $Username; contrasena = $plainPassword } | ConvertTo-Json -Compress
            $login = Invoke-RestMethod -Uri "$BaseUrl/api/auth/login" -Method Post -ContentType 'application/json' -Body $loginBody -TimeoutSec 20
            $token = $login.data.token
            if (-not $token) {
                throw 'El login no devolvio un token JWT.'
            }
            Add-Check 'JWT login' $true "Token emitido para $Username."

            $dashboard = Invoke-RestMethod `
                -Uri "$BaseUrl/api/admin/dashboard?dias=7" `
                -Method Get `
                -Headers @{ Authorization = "Bearer $token" } `
                -TimeoutSec 20
            Add-Check 'Dashboard administrador' ($dashboard.success -eq $true -and $null -ne $dashboard.data) 'JWT autenticado; dashboard administrativo respondio datos.'
        } catch {
            Add-Check 'JWT y dashboard' $false "No fue posible completar login/dashboard: $($_.Exception.Message)"
        } finally {
            $plainPassword = $null
            if ($passwordPointer -ne [IntPtr]::Zero) {
                [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer)
            }
        }
    } else {
        Add-Check 'JWT y dashboard' $false 'No se intento el login porque HTTPS no pudo validarse.'
    }
} else {
    $databaseDetail = 'Spring Boot no esta escuchando; verifica la conexion JDBC y el log cav.log.'
    $applicationLog = if ($settings.LOG_FILE) { $settings.LOG_FILE } else { Join-Path $CavHome 'logs\cav.log' }
    if (Test-Path -LiteralPath $applicationLog) {
        try {
            $databaseFailure = Get-Content -LiteralPath $applicationLog -Tail 500 |
                Select-String -Pattern 'Access denied for user|SQLState: 28000|ErrorCode: 1045|Communications link failure|Unknown database' |
                Select-Object -Last 1
            if ($databaseFailure) {
                $databaseDetail = "Ultimo error JDBC: $($databaseFailure.Line.Trim())"
            }
        } catch {
            $databaseDetail = "Spring Boot no escucha y no se pudo leer el log: $($_.Exception.Message)"
        }
    }
    Add-Check 'HTTPS y MySQL' $false "No se puede consultar health porque el puerto $backendPort no escucha. $databaseDetail"
    Add-Check 'Frontend dentro del JAR' $false 'No disponible hasta que Spring Boot inicie y abra su puerto HTTPS.'
    Add-Check 'JWT y dashboard' $false 'No se solicitaron credenciales porque el backend no esta escuchando.'
}

Show-CheckResults
if (@($results | Where-Object { -not $_.Passed }).Count -gt 0) {
    exit 1
}
Write-Host 'Todas las validaciones solicitadas pasaron.'
