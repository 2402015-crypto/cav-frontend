# Despliegue de producción CAV en Windows Server

## Arquitectura

- `C:\Servicios\CAV\cav.jar`: Spring Boot y frontend Vue incluido en el mismo JAR.
- MySQL Server local: `127.0.0.1:3306`, base `cav`. El puerto 3306 no debe publicarse en la red.
- FastALPR/FastAPI en `127.0.0.1:5000`; el puerto 5000 no debe publicarse en la red.
- HTTPS en el puerto 8443, servido directamente por Spring Boot/Tomcat.
- Los servicios Windows se administran con WinSW x64. El instalador descarga una versión fijada, comprueba SHA-256 y genera las configuraciones locales.

## Dependencias

Instala antes de iniciar la aplicación:

1. Windows Server x64, con permisos de administrador para registrar servicios y firewall.
2. Java 21 x64 (JRE basta para ejecutar el JAR; JDK requerido para compilar).
3. MySQL Server instalado como servicio local, escuchando en loopback en `3306`.
4. Python 3.11 o posterior x64 y Python Launcher (`py.exe`). El instalador crea `ocr-service\.venv` e instala `requirements_python.txt`.
5. Acceso saliente HTTPS durante la primera instalación para descargar paquetes Python y los modelos FastALPR/ONNX. No se requiere Node.js ni Maven en el servidor.
6. Certificado HTTPS emitido por una CA confiable para el hostname que utilizarán las tabletas, con Subject Alternative Name (DNS/IP) correspondiente. El JAR actual requiere un keystore PKCS12 en `C:\Servicios\CAV\cav-keystore.p12`, alias `cav`.

El keystore actualmente suministrado abre con la contraseña configurada, contiene una clave privada válida hasta noviembre de 2036 y el alias `cav`. Sin embargo, es autofirmado, no incluye SAN y su CN es `Bryan M`; Spring puede iniciar TLS con él, pero los navegadores no lo confiarán para `localhost`, una IP o el hostname real. Reemplázalo por un certificado confiable con SAN antes de usar cámara/OCR desde tablets; no desactives la validación del certificado.

## Generar el artefacto

En la máquina de build, desde `cav-frontend`:

```powershell
.\build-cav.ps1
```

Requiere Node.js/npm y JDK 21. Compila Vue, ejecuta `mvnw clean verify` y produce:

```text
cav-backend\backend-cav\target\cav.jar
```

Comprueba que el JAR lleva el frontend:

```powershell
jar tf .\cav-backend\backend-cav\target\cav.jar |
  Select-String 'BOOT-INF/classes/static/index.html'
```

Las credenciales MySQL son configuración de runtime; no se empaquetan en el JAR. Para actualizar solo la aplicación no reconstruyas ni reemplaces `.env.production` o el XML privado del servicio.

## Preparar el servidor

1. Instala y arranca MySQL. Crea/restaura el esquema `cav` desde `cav-backend\cav.sql`; `application-prod.properties` usa `ddl-auto=validate` y Flyway está desactivado, por lo que la aplicación no crea el esquema.
2. Copia el JAR a `C:\Servicios\CAV\cav.jar`.
3. Copia `app.py`, `detector.py` y `requirements_python.txt` desde `cav-backend\ocr-service` a `C:\Servicios\CAV\ocr-service`.
4. Coloca el keystore correspondiente en `C:\Servicios\CAV\cav-keystore.p12`; protege el archivo y la clave privada con ACL de administradores/SYSTEM.
5. Copia el contenido de `deploy\windows` a `C:\Servicios\CAV`, sin reemplazar el `.env.production` privado. Si aún no existe, parte de `.env.production.example`.
6. Configura `C:\Servicios\CAV\.env.production`. El archivo de ejemplo no contiene secretos. Restringe el archivo real a SYSTEM y Administradores:

```powershell
icacls C:\Servicios\CAV\.env.production /inheritance:r `
  /grant:r '*S-1-5-18:(F)' '*S-1-5-32-544:(F)'
```

El ejemplo configura `DB_USERNAME=cav_app` y deja un marcador en `DB_PASSWORD`. Sustitúyelo por una clave aleatoria local de al menos 32 caracteres. No guardes el valor real en Git ni dentro del JAR; el build empaqueta la aplicación, no las credenciales de runtime.

7. Copia `cav-app-user.sql.example` a `cav-app-user.sql` en `C:\Servicios\CAV`, sustituye ahí el marcador por la misma clave elegida para `DB_PASSWORD` y ejecútalo desde una sesión interactiva de MySQL. El archivo `.sql` local está excluido de Git. La cuenta recibe únicamente `SELECT`, `INSERT`, `UPDATE` y `DELETE` sobre `cav.*`; no requiere permisos para crear o alterar tablas, pues producción usa `ddl-auto=validate` y Flyway está desactivado.

8. Ejecuta PowerShell como administrador desde `C:\Servicios\CAV`. El instalador y `check-cav.ps1` deben ejecutarse elevados porque el archivo de entorno está restringido a SYSTEM y Administradores:

```powershell
.\install-cav-services.ps1
```

El instalador valida Java 21, JAR, variables, que la cuenta de BD no sea `root`, que la contraseña no sea el marcador y tenga al menos 32 caracteres, el secreto JWT, alias/contraseña PKCS12, MySQL local y dependencias Python; configura dos servicios automáticos con reinicio tras fallo. El XML del backend recibe las variables del `.env.production` durante la instalación. Descarga WinSW v2.14.2 x64 desde la publicación oficial y comprueba su SHA-256 antes de instalar. Añade una regla de firewall para TCP/8443 limitada a perfiles Domain/Private y `LocalSubnet`; no abre 3306 ni 5000.

## Inicio, validación y mantenimiento

```powershell
.\start-cav.ps1
.\check-cav.ps1 -BaseUrl https://<hostname-con-certificado>:8443 -Username <usuario-admin>
.\stop-cav.ps1
.\restart-cav.ps1
```

`check-cav.ps1` pide la contraseña de forma segura si no se proporciona. Comprueba `/health` del OCR, HTTPS con validación normal de certificados, `/actuator/health` (incluida la salud del datasource), el `index.html` del JAR, autenticación JWT y el dashboard administrativo. Requiere credenciales de un usuario administrador activo. No acepta una opción para saltarse la validación TLS.

### Diagnóstico de conexión MySQL

Si el log muestra `Access denied for user ... (error 1045)`, MySQL está rechazando el usuario/contraseña JDBC de Spring. El usuario administrador de CAV que solicita `check-cav.ps1` no es el usuario de MySQL. Para producción, usa una cuenta exclusiva de la aplicación en vez de `root`:

1. Crea la cuenta de aplicación en MySQL con una contraseña aleatoria fuerte. Copia `deploy\windows\cav-app-user.sql.example` a un archivo local `cav-app-user.sql` (excluido de Git) y reemplaza ambos marcadores por la misma clave local:

Los permisos requeridos en runtime son `SELECT`, `INSERT`, `UPDATE` y `DELETE` sobre `cav.*`. No concedas `GRANT OPTION`, permisos globales ni DDL a la aplicación. Si las cuentas ya existen, actualiza sus credenciales con `ALTER USER` y conserva los mismos grants. No pegues contraseñas en el chat ni las guardes en comandos de historial.
2. Pon `DB_USERNAME=cav_app` y la misma `DB_PASSWORD` en `C:\Servicios\CAV\.env.production`.
3. Para una instalación nueva, `install-cav-services.ps1` copia las variables a `CavBackendService.xml`. Si el servicio ya existe, actualiza también sus valores `DB_USERNAME` y `DB_PASSWORD` en ese XML protegido; WinSW no vuelve a leer `.env.production` por sí solo. Conserva las ACL restringidas de ambos archivos.
4. Inicia/reinicia `CavBackendService` y confirma que el puerto de `SERVER_PORT` (por defecto `8443`) escucha. Luego ejecuta `check-cav.ps1` de nuevo.

El check muestra el estado del servicio y, por separado, si Spring abrió el puerto HTTPS. `Running` en WinSW no garantiza que la aplicación haya completado el arranque. Si no escucha, revisa `C:\Servicios\CAV\logs\cav.log` y corrige el primer error JDBC antes de probar login o dashboard.

Logs:

- Spring escribe el log actual en `C:\Servicios\CAV\logs\cav.log`. Logback comprime los archivos rotados con fecha e índice (por ejemplo, `cav.log.2026-12-03.0.gz`), limita cada archivo a 20 MB, conserva hasta 30 días y aplica un máximo total de 1 GB.
- WinSW guarda stdout/stderr en subdirectorios bajo `C:\Servicios\CAV\logs` y los reinicia al arrancar cada servicio; estos archivos corresponden a la ejecución actual. El log de Spring se conserva entre reinicios mediante archivos rotados por fecha.
- Los límites se ajustan mediante `LOG_MAX_FILE_SIZE`, `LOG_MAX_HISTORY` y `LOG_TOTAL_SIZE_CAP` en `.env.production`.

Para quitar solo servicios y regla de firewall, sin borrar datos:

```powershell
.\remove-cav-services.ps1
```

Este comando conserva JAR, OCR, `.env.production`, keystore, base de datos y logs. No uses `cav.sql` para actualizar una base existente: contiene esquema y datos iniciales. Para actualizaciones, detén el backend, respalda MySQL, reemplaza el JAR, inicia y repite las validaciones. Versiona y ensaya cualquier cambio de esquema por separado.

## Respaldo y restauración de MySQL

Mantén un usuario de backup separado y usa contraseña interactiva:

```powershell
New-Item -ItemType Directory -Force C:\Servicios\CAV\backups | Out-Null
mysqldump.exe -h 127.0.0.1 -u cav_backup -p --single-transaction `
  --routines --triggers --events cav `
  --result-file="C:\Servicios\CAV\backups\cav-$(Get-Date -Format yyyyMMdd-HHmmss).sql"
```

Prueba restauraciones periódicas en una base aislada. No restaures sobre producción sin confirmar destino y respaldo; detén Spring antes de una restauración.

## Requisitos a confirmar en el servidor destino

- Instalar e iniciar MySQL, crear/restaurar `cav` y asegurar que `cav_app` tenga acceso JDBC según los grants documentados.
- Instalar Java 21 y Python 3.11+ x64 en el Windows Server destino.
- Copiar el JAR, el código OCR y el keystore a `C:\Servicios\CAV`.
- Emitir/instalar un certificado confiable con SAN para el nombre real del servidor. El certificado actual no cumple esa condición, aunque el archivo PKCS12 y contraseña son válidos.
- Permitir HTTPS 8443 desde la LAN donde están las tablets. La regla creada no publica puertos MySQL/OCR.
- Permitir salida HTTPS para instalar Python packages y obtener modelos FastALPR en el primer arranque, o preparar previamente el entorno/modelos en una instalación aislada.
