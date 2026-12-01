# Instalacion de CAV en Windows Server

Esta guia instala el backend ejecutable, el frontend incluido dentro del JAR, MySQL y el servicio OCR separado. No usa Docker ni Nginx. El proceso de produccion usa TLS directamente en Spring Boot para que las tabletas puedan utilizar la camara.

## Directorios sugeridos

```text
C:\CAV\
  app\cav.jar
  config\cav-server.p12
  ocr\app.py
  ocr\requirements_python.txt
  ocr\run-ocr.ps1
  logs\
  backups\
```

Restringe los permisos de `config`, `logs` y `backups` a administradores y a la cuenta de servicio de CAV.

## 1. Instalar Java

Instala Java 21 x64 (JDK para construir; runtime/JRE compatible puede ejecutar el JAR) y configura `JAVA_HOME` para la cuenta de servicio. Agrega `%JAVA_HOME%\bin` al `PATH` y verifica:

```powershell
java --version
$env:JAVA_HOME
```

El proyecto fija `java.version=21`; Java 17 no basta para compilar este proyecto.

## 2. Instalar MySQL

Instala MySQL 8.0 o 8.4 x64, configura el servicio para iniciar automaticamente y limita las conexiones entrantes. La base y el usuario de aplicacion deben estar preparados antes de iniciar Spring Boot.

## 3. Crear la base de datos y el usuario de aplicacion

El archivo de esquema inicial es `cav-backend/cav.sql`. El script crea la base `cav` y las tablas. Ejecutalo con una cuenta DBA desde la raiz del repositorio backend:

```powershell
Set-Location C:\Sistemas\CAV\cav-backend
cmd.exe /c 'mysql.exe -u root -p < "C:\Sistemas\CAV\cav-backend\cav.sql"'
```

Despues crea una cuenta restringida para el JAR desde MySQL:

```sql
CREATE USER 'cav_app'@'localhost' IDENTIFIED BY 'REEMPLAZAR_POR_UN_SECRETO_UNICO';
GRANT SELECT, INSERT, UPDATE, DELETE ON cav.* TO 'cav_app'@'localhost';
FLUSH PRIVILEGES;
```

No dejes el marcador de contraseña: genera un secreto y proporcionaselo a MySQL de forma segura. Si MySQL esta en otro host, limita el host del usuario a la IP del servidor CAV en vez de `%`, activa TLS y limita el puerto 3306 por firewall.

El SQL de migracion de desarrollo incluye una cuenta administrativa de pruebas. Antes de habilitar acceso de red, cambia/deshabilita esa cuenta y crea las cuentas reales con contraseñas nuevas. En produccion se desactiva Flyway y el esquema se valida, no se crea automaticamente.

## 4. Restaurar un respaldo SQL

Para una instalacion desde un respaldo consistente, detén CAV, confirma el nombre de la base incluida y restaura con una cuenta DBA. Si se usa el `cav.sql` inicial, ejecuta el paso anterior. Para otro dump:

```powershell
cmd.exe /c 'mysql.exe -u root -p cav < "C:\CAV\backups\cav-respaldo.sql"'
```

Verifica tablas, usuario inicial y permisos antes de iniciar la aplicacion. No mezcles un dump operativo con el SQL inicial sin revisar si ambos contienen `CREATE DATABASE`, datos semilla o diferencias de esquema.

## 5. Instalar Python y FastALPR

Instala Python x64 3.14 recomendado (minimo 3.11 con los pins actuales) y el Microsoft Visual C++ Redistributable x64 vigente. Copia desde `cav-backend/ocr-service` al servidor `app.py`, `requirements_python.txt` y `run-ocr.ps1`; el script `detector.py` solo se necesita para pruebas manuales.

```powershell
Set-Location C:\CAV\ocr
py -3.14 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r .\requirements_python.txt
.\.venv\Scripts\python.exe -m pip check
```

Los pesos ONNX predeterminados pueden descargarse durante la primera inferencia. Permite la descarga controlada desde el servidor o prepara el cache previamente con la misma version de Python y la misma cuenta Windows que ejecutara OCR. La cuenta debe poder escribir en su cache de modelos.

## 6. Configurar variables de entorno y TLS

Configura las variables en el entorno de la cuenta que ejecutara Java. Spring Boot no lee archivos `.env`. Evita `setx` para contraseñas, scripts versionados y argumentos de comando que dejen secretos en historial. Para una tarea/servicio de Windows, establece las variables bajo la cuenta de servicio y protege el acceso a la configuracion.

Variables obligatorias de produccion:

```text
SPRING_PROFILES_ACTIVE=prod
DB_URL=jdbc:mysql://127.0.0.1:3306/cav?serverTimezone=America/Cancun&sslMode=DISABLED
DB_USERNAME=cav_app
DB_PASSWORD=<secreto de MySQL>
JWT_SECRET=<secreto aleatorio propio, al menos 32 bytes>
SERVER_SSL_ENABLED=true
SERVER_SSL_KEY_STORE=file:C:/CAV/config/cav-server.p12
SERVER_SSL_KEY_STORE_PASSWORD=<secreto del keystore>
SERVER_SSL_KEY_STORE_TYPE=PKCS12
SERVER_SSL_KEY_ALIAS=<alias del certificado>
SERVER_PORT=8443
APP_TIME_ZONE=America/Cancun
OCR_BASE_URL=http://127.0.0.1:5000
```

`sslMode=DISABLED` es aceptable unicamente cuando MySQL esta en el mismo host y la conexion se mantiene por loopback. Para MySQL remoto, usa `sslMode=VERIFY_IDENTITY` y configura la confianza de la CA. `CORS_ALLOWED_ORIGINS` se puede dejar vacia porque la interfaz y el API comparten origen. No usar `*`.

El certificado PKCS12 debe corresponder al DNS usado por las tabletas e incluirlo en Subject Alternative Name (SAN); las tabletas deben confiar en su cadena. Un certificado autofirmado no confiable no habilita correctamente `getUserMedia`. TLS se termina en el Tomcat incluido en Spring Boot; no se requiere Nginx.

Opcionales: `JWT_EXPIRATION_MINUTES=480`, `OCR_CONNECT_TIMEOUT_MS=2000`, `OCR_READ_TIMEOUT_MS=30000`, `LOG_FILE=C:/CAV/logs/cav.log`, `LOG_LEVEL=INFO`, `APP_LOG_LEVEL=INFO`, `LOG_MAX_FILE_SIZE=20MB`, `LOG_MAX_HISTORY=30` y `LOG_TOTAL_SIZE_CAP=1GB`. La tabla completa esta en [requerimientos_cav.md](./requerimientos_cav.md).

## 7. Preparar e iniciar el OCR

Inicia el servicio en una ventana separada o bajo el Programador de tareas de Windows:

```powershell
Set-Location C:\CAV\ocr
.\run-ocr.ps1 -HostAddress 127.0.0.1 -Port 5000
```

Verifica desde el servidor:

```powershell
Invoke-RestMethod http://127.0.0.1:5000/health
```

La respuesta esperada es `status: ok`. No publiques el puerto 5000 a la LAN cuando el backend y OCR estan en el mismo equipo.

## 8. Copiar `cav.jar`

En la maquina de build, desde `cav-frontend`, genera el artefacto con:

```powershell
.\build-cav.ps1
```

El script compila Vue, ejecuta `mvnw clean verify` y genera `cav-backend/backend-cav/target/cav.jar`. Copialo al servidor:

```powershell
New-Item -ItemType Directory -Force C:\CAV\app | Out-Null
Copy-Item C:\Sistemas\CAV\cav-backend\backend-cav\target\cav.jar C:\CAV\app\cav.jar
```

El servidor de ejecucion no necesita Node.js ni Maven. El JAR incluye los archivos compilados del frontend.

## 9. Ejecutar el sistema

Desde la carpeta del JAR, con las variables de entorno de produccion ya disponibles:

```powershell
Set-Location C:\CAV\app
java -jar cav.jar
```

El perfil predeterminado es `prod`; el comando anterior usa HTTPS en 8443 y requiere DB, JWT y certificado configurados. Para una prueba temporal solo local, se puede desactivar TLS con `SERVER_SSL_ENABLED=false` y `SERVER_PORT=8080`, pero las tabletas remotas no podran usar la camara por HTTP.

Para operacion permanente, configura dos tareas de Windows (OCR y Java) con inicio automatico, cuenta de servicio dedicada, reinicio ante falla y directorio de trabajo `C:\CAV`. No ejecutes ambas aplicaciones bajo una cuenta administrativa.

## 10. Verificar funcionamiento

```powershell
Invoke-WebRequest https://localhost:8443/login
Invoke-RestMethod https://localhost:8443/actuator/health
Invoke-RestMethod http://127.0.0.1:5000/health
```

La primera URL debe devolver el HTML de Vue y el health debe mostrar `UP`. Si la verificacion TLS local falla por nombre del certificado, usa el DNS presente en el certificado. Luego valida:

1. Inicio de sesion con una cuenta no semilla; roles de administrador y operativo.
2. Recarga directa de `/operativo/historial` y `/admin/dashboard`.
3. Prueba de entrada, salida, observacion, auditoria y zona horaria.
4. Captura OCR en una tableta por HTTPS confiable, con modelos cargados.
5. Descarga y apertura de PDF/Excel en Chrome/Edge y en Office objetivo.
6. Logs sin secretos, escritura en directorio de logs, cierre/reinicio y restauracion de respaldo.

Swagger y OpenAPI estan deshabilitados en `prod`. El health endpoint no expone detalles sensibles.
