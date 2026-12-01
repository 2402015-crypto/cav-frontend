# Despliegue y mantenimiento de CAV

## Arquitectura de despliegue

- `cav.jar`: Spring Boot, API y recursos estaticos del frontend Vue.
- MySQL 8: servicio de base de datos; recomendado loopback si esta en el mismo servidor.
- `ocr-service`: proceso Python/FastAPI independiente que usa FastALPR y ONNX Runtime.
- HTTPS: servido por el Tomcat embebido en Spring Boot con keystore PKCS12. No se requiere Docker ni Nginx.

El directorio `dist` de Vue debe generarse antes del empaquetado Maven. La ruta puede sobreescribirse con `-Dfrontend.dist.dir=...`.

## Generar el JAR final

Requisitos de build: Node.js 22.18+ o 24.12+, npm, JDK 21, y acceso al Maven Wrapper/dependencias si no estan en cache.

Desde `cav-frontend`:

```powershell
.\build-cav.ps1
```

El script ejecuta `npm ci`, `npm run build`, y luego desde `cav-backend/backend-cav` ejecuta:

```powershell
.\mvnw.cmd --batch-mode "-Dfrontend.dist.dir=C:\ruta\cav-frontend\dist" clean verify
```

El resultado es `cav-backend/backend-cav/target/cav.jar`. Comprueba antes de copiar:

```powershell
jar tf C:\Sistemas\CAV\cav-backend\backend-cav\target\cav.jar |
  Select-String 'BOOT-INF/classes/static/(index.html|assets/)'
```

El JAR debe listar `BOOT-INF/classes/static/index.html` y recursos bajo `static/assets/`. `clean verify` tambien ejecuta las pruebas backend. No publiques `.env`, certificados, `target`, `node_modules`, entornos virtuales Python ni cache de modelos dentro del repositorio.

## Desplegar una nueva version

1. Generar y validar el JAR en una maquina de build limpia.
2. Registrar version/commit y checksum SHA-256 del artefacto.
3. Notificar mantenimiento y detener la tarea/proceso Java. Mantener OCR activo salvo cambio de sus dependencias.
4. Ejecutar respaldo de MySQL y probar que el archivo no este vacio.
5. Copiar `cav.jar` nuevo a una carpeta temporal; verificar checksum y permisos.
6. Renombrar el JAR activo a `cav-previous.jar` y mover el nuevo a `C:\CAV\app\cav.jar`. Windows no permite reemplazar el archivo mientras Java lo tiene abierto; detener primero el proceso.
7. Si la version requiere cambios de esquema, revisar y ejecutar el SQL de migracion aprobado antes de arrancar. Flyway esta desactivado en produccion y Hibernate solo valida el esquema.
8. Arrancar Java, revisar `C:\CAV\logs\cav.log`, HTTPS, health, acceso y OCR.
9. Mantener la version anterior y el respaldo hasta aprobar la verificacion funcional.

No sobrescribir bases de datos reales con `cav.sql`; es un esquema/seed inicial. Para evolucionar el esquema, crear una migracion SQL versionada, ensayarla sobre una copia restaurada y documentar compatibilidad de rollback.

## Reiniciar y detener

En la consola que ejecuto Java, `Ctrl+C` detiene el proceso. Luego:

```powershell
Set-Location C:\CAV\app
java -jar cav.jar
```

En el Programador de tareas, configura acciones separadas para OCR (`powershell.exe -NoProfile -File C:\CAV\ocr\run-ocr.ps1`) y Java (`java.exe -jar C:\CAV\app\cav.jar`), con directorio de trabajo adecuado, inicio automatico y reinicio si falla. Detener la tarea correspondiente antes de reemplazar el JAR. Los secretos deben estar disponibles para la cuenta de servicio; no incrustarlos en los argumentos de la tarea.

Verificacion rapida despues de reiniciar:

```powershell
Invoke-RestMethod https://localhost:8443/actuator/health
Invoke-RestMethod http://127.0.0.1:5000/health
```

## Reemplazo y rollback

Si la version nueva falla:

1. Detener Java y conservar los logs de error.
2. Restaurar `cav-previous.jar` como `cav.jar`.
3. Revertir el cambio de esquema solo con un plan de rollback probado; en caso contrario restaurar la base de datos desde el respaldo y considerar las escrituras posteriores.
4. Reiniciar y repetir health, login y flujos minimos.
5. No borrar logs, respaldos ni versiones anteriores hasta cerrar el incidente.

## Respaldos

Ejemplo de respaldo consistente para MySQL/InnoDB (el cliente solicita la contraseña):

```powershell
New-Item -ItemType Directory -Force C:\CAV\backups | Out-Null
mysqldump.exe -u cav_backup -p --single-transaction --routines --triggers --events cav `
  --result-file="C:\CAV\backups\cav-$(Get-Date -Format yyyyMMdd-HHmmss).sql"
```

Restringir ACL de `cav_backup` y los dumps. Guardar copias cifradas fuera del servidor, definir retencion y probar restauracion en una base aislada. Para restaurar, detener Java, verificar el nombre/base de destino, restaurar el dump y validar datos/esquema antes de reiniciar.

## Mantenimiento preventivo

- Aplicar parches Windows, Java 21, MySQL, Node de build y Python con una ventana de mantenimiento y pruebas previas.
- Revisar semanalmente health, logs, espacio, estado de servicios, cache ONNX, conexiones MySQL y crecimiento de respaldos.
- Revisar mensual/trimestralmente la restauracion, usuarios, roles, firewall y TLS/caducidad del certificado.
- Rotar secretos al cambiar personal/cuentas o ante sospecha; invalidar tokens existentes reiniciando la clave JWT y obligando a autenticar de nuevo.
- Mantener backups cifrados fuera del servidor y una copia de configuracion/keystore recuperable con acceso restringido.
- No actualizar paquetes OCR sin probar `pip check`, inicio, `/health` y una inferencia con imagenes de validacion; fijar versiones y revisar licencias/modelos.
- No exponer `/actuator` mas alla de health/info ni habilitar Swagger en produccion.
- Comprobar mensualmente una descarga de cada reporte. El Excel actual es HTML con extension `.xls`, no `.xlsx`; el PDF actual es de una pagina y puede cortar listas largas.
- Realizar pruebas de concurrencia y retencion antes de fijar hardware, tamaño maximo de logs y politica de datos.

## Seguridad de red

En produccion usa HTTPS confiable en `8443`. Si se coloca IIS u otro proxy TLS en el futuro, configurar `server.forward-headers-strategy` y terminar TLS en un solo punto documentado. Sin TLS, no transmitir credenciales/JWT por una red no confiable. No abrir a internet MySQL 3306 ni OCR 5000; el 5173 de Vite es solo desarrollo.
