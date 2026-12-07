# Cambios y despliegue en Windows Server

## Alcance

Este procedimiento describe el flujo entre la máquina de desarrollo y el servidor productivo existente. El frontend Vue se empaqueta dentro de `cav.jar`; el backend Java y el servicio OCR se ejecutan como servicios Windows administrados por WinSW. Las instrucciones cubren la preparación inicial del servidor y las actualizaciones de una instalación activa.

La carpeta `deploy/windows` contiene los scripts ejecutables. El README del backend documenta configuración de aplicación, JWT, HTTPS, MySQL, logs y respaldos; este documento especifica el ciclo de entrega y operación en el servidor.

## Repositorios y rutas

El build integrado espera ambos repositorios en directorios hermanos:

```text
C:\Sistemas\CAV\
├── cav-frontend\
└── cav-backend\
```

La instalación de producción utiliza `C:\Servicios\CAV`. No confundir la ruta de build con la ruta de despliegue.

## Requisitos

### Máquina de desarrollo

- Node.js y npm dentro de los rangos declarados en `cav-frontend/package.json`.
- JDK 21.
- Maven Wrapper y acceso a los repositorios de paquetes si las dependencias aún no están en caché.
- Los repositorios frontend y backend en las rutas hermanas anteriores.

### Servidor Windows

- Windows Server x64 y una sesión de PowerShell elevada para instalar o quitar servicios.
- Java 21.
- MySQL local escuchando en `127.0.0.1:3307`, con la base `cav` creada y el usuario de aplicación configurado.
- Python 3.11 o posterior x64 y Python Launcher (`py.exe`).
- Certificado PKCS12 válido en `C:\Servicios\CAV\cav-keystore.p12`, con alias `cav`.
- Conectividad saliente para instalar dependencias Python y obtener WinSW si no está presente. La primera carga de modelos OCR también puede requerir acceso a los repositorios de modelos.

El instalador detecta un servicio MySQL cuyo nombre empieza con `MySQL`. Si el servicio tiene otro nombre, se proporciona explícitamente mediante `-MySqlServiceName`.

## Build y pruebas en desarrollo

Desde la raíz del repositorio frontend:

```powershell
Set-Location C:\Sistemas\CAV\cav-frontend
npm ci
npm test
.\build-cav.ps1
```

`build-cav.ps1` valida JDK 21, vuelve a instalar las dependencias frontend con `npm ci`, ejecuta `npm run build` y después `mvnw clean verify` con el `dist` del frontend. El build integrado genera:

```text
C:\Sistemas\CAV\cav-backend\backend-cav\target\cav.jar
```

El comando `npm test` se ejecuta por separado; el script integrado no invoca la suite de pruebas JavaScript. No entregar el JAR si las pruebas o el build fallan.

## Preparación del paquete de transferencia

Para una actualización normal del backend/frontend, el único artefacto obligatorio es `cav.jar`. Para una instalación inicial o un cambio del servicio OCR, prepara el paquete completo con scripts y archivos OCR:

```powershell
$release = 'C:\Sistemas\CAV\release\CAV'
$frontend = 'C:\Sistemas\CAV\cav-frontend'
$backend = 'C:\Sistemas\CAV\cav-backend'

New-Item -ItemType Directory -Force -Path (Join-Path $release 'ocr-service') | Out-Null
Copy-Item (Join-Path $backend 'backend-cav\target\cav.jar') (Join-Path $release 'cav.jar') -Force

$deploymentFiles = @(
    'check-cav.ps1',
    'install-cav-services.ps1',
    'remove-cav-services.ps1',
    'restart-cav.ps1',
    'start-cav.ps1',
    'stop-cav.ps1',
    '.env.production.example',
    'cav-app-user.sql.example'
)
foreach ($file in $deploymentFiles) {
    Copy-Item (Join-Path $frontend "deploy\windows\$file") (Join-Path $release $file) -Force
}

Copy-Item (Join-Path $backend 'ocr-service\app.py') (Join-Path $release 'ocr-service\app.py') -Force
Copy-Item (Join-Path $backend 'ocr-service\requirements_python.txt') (Join-Path $release 'ocr-service\requirements_python.txt') -Force
```

Transfiere el contenido de `C:\Sistemas\CAV\release\CAV` al servidor por un medio autorizado. No incluyas en el paquete `.env.production`, `cav-keystore.p12`, contraseñas, XML generados de WinSW, bases de datos, logs, `.venv` ni cachés de modelos. La plantilla `.env.production.example` no sustituye al archivo real y no contiene secretos.

## Preparación inicial del servidor

Esta sección se aplica una sola vez por entorno:

1. Instala y configura MySQL para escuchar en loopback en el puerto `3307`. Crea o restaura el esquema desde `cav.sql` con una cuenta DBA; Hibernate valida el esquema y no lo crea durante el arranque.
2. Crea `cav_app` desde `cav-app-user.sql.example`, reemplazando el marcador localmente. La plantilla otorga `SELECT`, `INSERT`, `UPDATE` y `DELETE` sobre `cav.*`.
3. Instala Java 21, Python 3.11 o posterior x64 y MySQL Server. Verifica la conexión local de MySQL antes de instalar los servicios.
4. Copia el paquete de transferencia a `C:\Servicios\CAV`. Coloca el keystore existente o el certificado aprobado en esa carpeta con el nombre `cav-keystore.p12`.
5. Crea `C:\Servicios\CAV\.env.production` a partir de `.env.production.example` y configura allí los valores reales. La URL de base de datos requerida por el instalador es `jdbc:mysql://127.0.0.1:3307/cav`. Configura también usuario/contraseña MySQL, `JWT_SECRET` Base64 de al menos 32 bytes decodificados y credenciales/ruta del keystore.
6. Conserva el `.env.production` real y el keystore en el servidor. No los sustituyas por plantillas durante actualizaciones.
7. Abre PowerShell como administrador y ejecuta:

```powershell
Set-Location C:\Servicios\CAV
.\install-cav-services.ps1
```

El instalador valida configuración, MySQL, Java, JAR y certificado; crea `ocr-service\.venv` si falta, instala los paquetes de `requirements_python.txt`, ejecuta `pip check`, registra los servicios `CavOcrService` y `CavBackendService`, y los inicia. Si WinSW no existe, lo descarga y comprueba su SHA-256. El instalador crea una regla de firewall para HTTPS en `SERVER_PORT` (8443 por defecto); no abre los puertos 3307 ni 5000.

Si el servicio MySQL no empieza por `MySQL`, indica su nombre:

```powershell
.\install-cav-services.ps1 -MySqlServiceName '<nombre-del-servicio>'
```

La instalación requiere que no haya servicios CAV ya registrados. Para reinstalar los servicios, detén y quita las instalaciones existentes primero con `stop-cav.ps1` y `remove-cav-services.ps1`. El desinstalador elimina servicios y regla de firewall, pero conserva JAR, datos, configuración y logs. No uses reinstalación para una actualización ordinaria.

### Instalación manual de dependencias OCR

El instalador de servicios realiza estos pasos automáticamente. Para preparar o reparar el entorno de forma manual, desde `C:\Servicios\CAV\ocr-service`:

```powershell
py -3.11 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r .\requirements_python.txt
.\.venv\Scripts\python.exe -m pip check
```

No se copia el entorno virtual desde desarrollo: se crea en el servidor con su versión local de Python.

## Actualización de una instalación existente

Para cambios únicamente en el frontend o backend:

1. Construye y prueba en la máquina de desarrollo.
2. Transfiere el nuevo `cav.jar` al directorio de servicio, sin sobrescribir todavía el archivo desplegado.
3. En PowerShell del servidor:

```powershell
Set-Location C:\Servicios\CAV
$backupDirectory = 'C:\Servicios\CAV\backups'
$backupJar = Join-Path $backupDirectory ("cav-{0}.jar" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $backupDirectory | Out-Null
.\stop-cav.ps1
Copy-Item .\cav.jar $backupJar
Copy-Item '<ruta-de-transferencia>\cav.jar' .\cav.jar -Force
.\start-cav.ps1
```

4. Comprueba los servicios y la aplicación:

```powershell
$baseUrl = 'https://<nombre-DNS-incluido-en-el-certificado>:8443'
.\check-cav.ps1 -BaseUrl $baseUrl -Username '<usuario-administrador-CAV>'
```

`check-cav.ps1` solicita la contraseña CAV de forma segura si no se proporciona como argumento. Verifica estado de servicios, OCR, listener HTTPS, health de Spring/MySQL, frontend empaquetado y, con credenciales, login JWT y dashboard. La validación TLS normal permanece habilitada.

Si el JAR nuevo no inicia o la comprobación falla, detén los servicios, restaura el JAR de respaldo, inicia de nuevo y analiza `logs\cav.log` y la salida de WinSW. No restaures ni sustituyas `.env.production` como parte de un rollback de binarios.

### Cambios del OCR

Si el cambio incluye `app.py` o `requirements_python.txt`, transfiere esos archivos además del JAR si el backend también cambió. Detén los servicios antes de reemplazar los archivos OCR. Cuando cambie `requirements_python.txt`, actualiza el entorno virtual del servidor:

```powershell
Set-Location C:\Servicios\CAV
.\stop-cav.ps1
Copy-Item '<ruta-de-transferencia>\ocr-service\app.py' .\ocr-service\app.py -Force
Copy-Item '<ruta-de-transferencia>\ocr-service\requirements_python.txt' .\ocr-service\requirements_python.txt -Force
.\ocr-service\.venv\Scripts\python.exe -m pip install -r .\ocr-service\requirements_python.txt
.\ocr-service\.venv\Scripts\python.exe -m pip check
.\start-cav.ps1
.\check-cav.ps1
```

Si la instalación de dependencias falla, no continúes con el arranque del servicio OCR; conserva los archivos y el entorno anteriores o restaura las versiones guardadas antes de iniciar.

El frontend usa `vite-plugin-pwa` con `registerType: 'autoUpdate'`; Workbox descarga los recursos estáticos y excluye las respuestas de `/api`. Al detectar que el nuevo service worker está activo, la interfaz muestra un aviso y deja la recarga en manos del usuario para evitar interrumpir una operación. La PWA no implementa fallback de navegación, registros offline ni sincronización. Después de desplegar el JAR, confirma el aviso o recarga la aplicación cuando sea seguro; no es necesario borrar los datos del sitio para actualizar el bundle.

## Scripts de operación

Ejecutar desde `C:\Servicios\CAV`; detener, iniciar, validar y reiniciar no requieren volver a registrar los servicios.

| Script | Función |
|---|---|
| `install-cav-services.ps1` | Instala dependencias que falten, registra y arranca los dos servicios. Requiere PowerShell elevado y que no existan servicios CAV registrados. |
| `start-cav.ps1` | Inicia OCR y backend si están detenidos. |
| `stop-cav.ps1` | Detiene backend y OCR; conserva los servicios registrados. |
| `restart-cav.ps1` | Ejecuta detención e inicio de ambos servicios. |
| `check-cav.ps1` | Valida configuración, servicios, OCR, HTTPS, frontend y autenticación opcional. |
| `remove-cav-services.ps1` | Detiene y desinstala servicios y regla de firewall; conserva los archivos y datos de la aplicación. |

Los scripts de servicios están configurados para `C:\Servicios\CAV` de manera predeterminada. Las rutas alternativas pueden proporcionarse con `-CavHome`.

## Reglas de seguridad y conservación

- Nunca copiar credenciales reales, keystore, `.env.production` o los XML privados desde la máquina de desarrollo a paquetes compartidos.
- En actualizaciones, reemplazar solo los artefactos que cambiaron. No volver a generar los XML de WinSW ni reinstalar servicios para un cambio normal del JAR.
- Mantener MySQL y OCR en loopback; publicar solo el puerto HTTPS necesario para los clientes.
- Respaldar la base de datos por separado del JAR. La operación de backup/restauración se documenta en el README del backend.
- No borrar el JAR anterior hasta verificar la nueva versión y conservar el respaldo según la política del servidor.
- Para cambios en esquema, revisar las migraciones y respaldar MySQL antes del despliegue. Producción mantiene Flyway deshabilitado y `ddl-auto=validate`.
