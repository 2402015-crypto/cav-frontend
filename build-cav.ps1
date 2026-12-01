$ErrorActionPreference = 'Stop'

$frontendRoot = $PSScriptRoot
$backendRoot = Join-Path $frontendRoot '..\cav-backend\backend-cav'
$frontendDist = Join-Path $frontendRoot 'dist'

if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    throw 'Node.js y npm deben estar instalados antes de generar el build.'
}
$javaExecutable = if ($env:JAVA_HOME) {
    Join-Path $env:JAVA_HOME 'bin\java.exe'
} else {
    (Get-Command java -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source)
}
if (-not $javaExecutable -or -not (Test-Path $javaExecutable)) {
    throw 'Instala un JDK 21 y configura JAVA_HOME o agrega java al PATH.'
}

$javaVersion = (& $javaExecutable --version 2>&1 | Select-Object -First 1)
if ($javaVersion -notmatch '21') {
    throw "El build requiere JDK 21. Java detectado: $javaVersion"
}
if (-not $env:JAVA_HOME) {
    $env:JAVA_HOME = Split-Path -Parent (Split-Path -Parent $javaExecutable)
}
$env:PATH = "$(Join-Path $env:JAVA_HOME 'bin');$env:PATH"
if (-not (Test-Path (Join-Path $backendRoot 'mvnw.cmd'))) {
    throw "No se encontró el Maven Wrapper del backend: $backendRoot"
}

Push-Location $frontendRoot
try {
    & npm ci
    if ($LASTEXITCODE -ne 0) {
        throw 'npm ci falló.'
    }

    & npm run build
    if ($LASTEXITCODE -ne 0) {
        throw 'npm run build falló.'
    }
} finally {
    Pop-Location
}

if (-not (Test-Path (Join-Path $frontendDist 'index.html'))) {
    throw 'El build de Vue no generó dist\index.html.'
}

Push-Location $backendRoot
try {
    & .\mvnw.cmd --batch-mode "-Dfrontend.dist.dir=$frontendDist" clean verify
    if ($LASTEXITCODE -ne 0) {
        throw 'Maven clean verify falló.'
    }
} finally {
    Pop-Location
}

$jarPath = Join-Path $backendRoot 'target\cav.jar'
if (-not (Test-Path $jarPath)) {
    throw "No se generó el archivo esperado: $jarPath"
}

Write-Host "JAR de producción generado: $jarPath"
