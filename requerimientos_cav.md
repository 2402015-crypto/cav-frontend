# Requerimientos del sistema CAV

## Alcance y estado de validacion

CAV se despliega como una aplicacion Spring Boot ejecutable (`cav.jar`) que sirve el build estatico de Vue desde el mismo origen. El OCR es un servicio Python/FastAPI separado y MySQL conserva la persistencia. No se requiere Docker ni Nginx.

Los valores de capacidad siguientes son estimaciones iniciales para una instalacion pequeña o mediana; no se han medido con la concurrencia ni la retencion de datos reales del hotel. Antes de abrir el sistema a usuarios, se debe ejecutar una prueba de carga y restaurar un respaldo en un entorno de ensayo. En este equipo se verificaron el build del frontend y una inferencia FastALPR sobre `pl.jpg`; no hay cliente/servidor MySQL instalado para una prueba de integracion contra MySQL.

## Requisitos de hardware

| Recurso | Minimo para piloto | Recomendado para operacion |
|---|---:|---:|
| CPU | 4 nucleos x64 | 8 nucleos x64 |
| RAM | 8 GB | 16 GB o mas |
| Disco | 20 GB libres en SSD, aparte del sistema operativo | 100 GB SSD o mas, dimensionado por datos y politica de respaldos |
| GPU | No requerida; ONNX Runtime puede usar CPU | Opcional; no habilitar aceleracion sin validar drivers y el proveedor ONNX |
| Red | LAN estable entre tabletas, servidor y MySQL | LAN cableada para el servidor, VLAN y DNS interno |

Reservar espacio adicional para los pesos/cache del OCR, registros, respaldos y futuras versiones. El tamaño real de la base de datos depende de la retencion y del volumen diario; monitorear crecimiento y ajustar el disco. Java, MySQL y OCR en una sola maquina requieren mas RAM que las cifras minimas.

## Sistema operativo y runtimes

| Componente | Minimo | Recomendado / evidencia |
|---|---|---|
| Servidor | Windows Server 2019 x64 o posterior | Windows Server 2022/2025 x64 actualizado. La aplicacion no ha sido certificada en esas versiones; validar en staging. |
| Java | Java 21 para este proyecto | JDK 21 LTS con el ultimo parche disponible. El POM fija `java.version=21`; aunque Spring Boot 4.1.1 puede admitir Java 17+, el codigo se compila para Java 21. |
| Maven | No se requiere instalado globalmente | Maven Wrapper 3.9.16 incluido; requiere red al descargar Maven/dependencias si no estan cacheadas. |
| Node.js | No se requiere en el servidor de ejecucion | Para compilar el frontend: Node.js 22.18+ o 24.12+ y npm, segun `package.json`. El build actual se valido con Node 24.21. |
| MySQL | MySQL 8.0 | MySQL 8.4 LTS, despues de validar `cav.sql` y el esquema en staging. El archivo SQL del proyecto indica MySQL 8. |
| Python | Python 3.11 x64 | Python 3.14 x64; el entorno OCR local usa Python 3.14.7 y paso `pip check`, arranque FastAPI e inferencia de muestra. |
| Navegador | Version actual de Chrome o Edge | Mantener Chrome/Edge actualizados en las tabletas. El acceso a camara requiere HTTPS confiable fuera de `localhost`. |

La version minima Python efectiva es 3.11 porque el pin de ONNX Runtime requiere Python 3.11 o posterior; el codigo tambien utiliza sintaxis de Python 3.10. Las dependencias estan enumeradas en `cav-backend/ocr-service/requirements_python.txt`.

## Dependencias Python del OCR

El servicio usa CPU por defecto; no requiere CUDA ni una GPU dedicada.

| Paquete directo | Version fijada |
|---|---:|
| `fast-alpr[onnx]` | 0.4.0 |
| `onnxruntime` | 1.31.1 |
| `opencv-python-headless` | 5.0.0.93 |
| `fastapi` | 0.162.0 |
| `uvicorn[standard]` | 0.54.0 |

Los paquetes transitivos son resueltos por pip. Mantener el archivo de requisitos fijado, crear un entorno virtual dedicado y ejecutar `python -m pip check` despues de instalar. No mezclar instalaciones `opencv-python` y `opencv-python-headless` en el mismo entorno. ONNX Runtime en Windows puede requerir el Microsoft Visual C++ Redistributable x64 vigente.

FastALPR y sus modelos pueden requerir descarga de pesos durante la primera inicializacion/inferencia. Permitir salida HTTPS hacia los repositorios de modelos aprobados o precargar el cache en un proceso controlado; reservar espacio persistente y no borrar el cache al actualizar. La prueba local dio una deteccion para la imagen de muestra `pl.jpg`, pero no sustituye pruebas con placas reales, distintas iluminaciones y camaras de produccion. Revisar las licencias de los pesos/modelos elegidos antes de distribuirlos.

## Puertos

| Puerto | Uso | Regla recomendada |
|---:|---|---|
| 8443/TCP | Spring Boot HTTPS en produccion (configurable con `SERVER_PORT`) | Permitir solo desde las VLAN/IP de usuarios autorizados. |
| 8080/TCP | Spring Boot HTTP en desarrollo; no usar para camara remota en produccion | Bloquear en firewall de produccion, salvo prueba local temporal. |
| 3306/TCP | MySQL | No publicar a internet. Si MySQL esta en otro servidor, permitir unicamente la IP del servidor CAV y exigir TLS. |
| 5000/TCP | FastAPI OCR | Vincular a `127.0.0.1`; no abrir a la LAN. Si OCR reside en otro host, permitir solo la IP del backend y usar una red privada protegida. |
| 5173/TCP | Servidor de desarrollo Vite | No habilitar en produccion. |
| 443/TCP | HTTPS si se usa un proxy IIS o balanceador futuro | No se requiere si el acceso HTTPS se entrega directamente en 8443. |

No usar `CORS_ALLOWED_ORIGINS=*`. El frontend y API comparten origen cuando se sirve desde el JAR, por lo que no se requiere CORS para el funcionamiento normal.

## Variables de entorno

Configurar las variables en el entorno del usuario/cuenta de servicio que ejecuta Java. No guardar secretos en Git, `.env.example`, scripts ni comandos de instalacion compartidos. Spring Boot no carga `.env` por si mismo; el importador de `run-cav.ps1` es solo para desarrollo.

| Variable | Requerida | Valor/uso |
|---|---|---|
| `SPRING_PROFILES_ACTIVE` | No | `prod`; el perfil por defecto del JAR tambien es `prod`. |
| `SERVER_PORT` | No | `8443` en `prod`; `8080` en `dev`. |
| `SERVER_ADDRESS` | No | `0.0.0.0` para acceso de la LAN; restringir con firewall. |
| `SERVER_SSL_ENABLED` | En prod | `true`; TLS integrado en Tomcat. |
| `SERVER_SSL_KEY_STORE` | En prod | Ruta `file:C:/CAV/config/cav-server.p12` del certificado PKCS12. |
| `SERVER_SSL_KEY_STORE_PASSWORD` | En prod | Contraseña del keystore; administrar como secreto. |
| `SERVER_SSL_KEY_STORE_TYPE` | No | `PKCS12`. |
| `SERVER_SSL_KEY_ALIAS` | En prod | Alias del certificado dentro del keystore. |
| `DB_URL` | En prod | URL JDBC para MySQL `cav`; no incluir usuario ni contraseña en la URL. |
| `DB_USERNAME` / `DB_PASSWORD` | En prod | Cuenta MySQL de aplicacion, con privilegios minimos. |
| `CORS_ALLOWED_ORIGINS` | No | Vacio si UI/API comparten origen. Si se separan, lista de origenes exactos separados por coma. |
| `JWT_SECRET` | En prod | Secreto aleatorio de al menos 32 bytes; no reutilizar la clave de desarrollo. |
| `JWT_EXPIRATION_MINUTES` | No | `480` por defecto (8 horas). |
| `APP_TIME_ZONE` | No | `America/Cancun`. Mantener consistente con JVM y MySQL. |
| `OCR_BASE_URL` | No | `http://127.0.0.1:5000`; cambiar solo si OCR vive en otro host. |
| `OCR_CONNECT_TIMEOUT_MS` | No | `2000` ms por defecto. |
| `OCR_READ_TIMEOUT_MS` | No | `30000` ms por defecto; el frontend espera al menos 35 segundos. |
| `LOG_FILE` | No | `logs/cav.log`; usar ruta absoluta con permisos de escritura en produccion. |
| `LOG_LEVEL` / `APP_LOG_LEVEL` | No | `INFO`. No dejar `DEBUG` en produccion salvo diagnostico temporal. |
| `LOG_MAX_FILE_SIZE` | No | `20MB` por archivo. |
| `LOG_MAX_HISTORY` | No | `30` archivos historicos. |
| `LOG_TOTAL_SIZE_CAP` | No | `1GB` total de logs. |
| `VITE_API_URL` | Build solamente | Dejar vacia para produccion same-origin; el cliente usa `/api`. No colocar secretos. |

Para MySQL local, `DB_URL` puede apuntar a `127.0.0.1` y usar `sslMode=DISABLED` solo en loopback. Para MySQL remoto, configurar TLS con `sslMode=VERIFY_IDENTITY` y la CA/certificados del servidor. El servidor CAV requiere un certificado HTTPS confiable por las tabletas para habilitar la camara.

## Permisos del sistema

- Ejecutar Java y Python bajo una cuenta de servicio dedicada, sin privilegios de administrador.
- Permitir lectura del JAR, del codigo OCR, del keystore y de la configuracion; escritura solo en logs, cache/modelos OCR y respaldos.
- Restringir ACL del keystore y de cualquier archivo con secretos al administrador y a la cuenta de servicio.
- La cuenta MySQL de la aplicacion no debe ser `root`; el esquema se crea/restaura antes de ejecutar el JAR, y Hibernate usa `ddl-auto=validate`.
- Mantener el directorio de trabajo estable para que rutas relativas de logs y cache no cambien.

## Instalacion y actualizacion

Los pasos completos estan en [INSTALACION_CAV.md](./INSTALACION_CAV.md). La compilacion integrada se realiza desde `cav-frontend` con `.\build-cav.ps1`; genera `cav-backend/backend-cav/target/cav.jar`, que incluye el build estatico del frontend. La operacion de reemplazo, reinicio y mantenimiento esta en [DESPLIEGUE_CAV.md](./DESPLIEGUE_CAV.md).

## Respaldo y restauracion

- Respaldar MySQL con `mysqldump --single-transaction --routines --triggers --events`, proteger los archivos y comprobar periodicamente la restauracion en una base aislada.
- Respaldar por separado configuracion, certificados, logs que deban retenerse y cache OCR si se desea evitar volver a descargar modelos.
- Antes de restaurar, detener el backend para evitar escrituras concurrentes. Restaurar el SQL, revisar permisos y arrancar con `ddl-auto=validate`.
- No usar `cav.sql` como respaldo operacional recurrente si contiene datos de inicializacion; generar dumps con marca de tiempo y politica de retencion.

## Checklist posterior al despliegue

- [ ] `java --version` muestra Java 21 y el proceso inicia con perfil `prod`.
- [ ] HTTPS funciona con un certificado confiable y SAN correcto para el nombre DNS usado por las tabletas.
- [ ] `/actuator/health` responde `UP`; la conectividad MySQL esta activa y no hay credenciales en logs.
- [ ] `/login` y rutas Vue profundas, por ejemplo `/operativo/historial`, cargan y sobreviven a una recarga directa.
- [ ] El frontend consume `/api` en el mismo origen; el puerto 5173 no esta publicado.
- [ ] OCR `/health` responde localmente y una imagen de prueba autorizada es reconocida; modelos/cache persisten tras reinicio.
- [ ] Entrada, salida, bitacora, observaciones y tiempos de `America/Cancun` se verifican con datos de prueba.
- [ ] Descargar y abrir reportes PDF y Excel en los navegadores/Office objetivo; revisar limites descritos abajo.
- [ ] El usuario semilla de pruebas se cambio/deshabilito; las cuentas de operacion tienen roles correctos.
- [ ] Firewall, ACL, logs, respaldos y procedimiento de restauracion fueron revisados.

## Observaciones sobre reportes

Los reportes actuales se construyen en el navegador; el backend no tiene dependencias PDF/XLSX. La descarga Excel produce una tabla HTML con extension `.xls` (no un archivo Office Open XML `.xlsx`). El PDF se genera manualmente y los datos se dibujan en una sola pagina, por lo que reportes largos pueden recortarse; algunos caracteres se normalizan. La compilacion comprueba el empaquetado del frontend, no la apertura del archivo en Excel/Acrobat. Para reportes auditables de alto volumen se recomienda migrar a una libreria PDF y XLSX real y agregar pruebas de archivos con muchas filas.

## Referencias tecnicas

- Spring Boot 4.1 system requirements: https://docs.spring.io/spring-boot/system-requirements.html
- FastALPR: https://github.com/ankandrew/fast-alpr
- ONNX Runtime installation and Windows notes: https://onnxruntime.ai/docs/install/
- MySQL documentation: https://dev.mysql.com/doc/
