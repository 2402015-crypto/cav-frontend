# Control de Acceso Vehicular (CAV)

## Descripción general

CAV es una aplicación web para registrar y consultar accesos vehiculares. La interfaz Vue se compila junto con el backend Spring Boot; el servicio Python procesa capturas de placas y MySQL conserva los datos operativos.

## Arquitectura completa

```mermaid
flowchart LR
    Tablet["Navegador de operación"] -->|HTTPS :8443| Backend["Spring Boot + Vue estático"]
    Backend -->|JDBC :3307| MySQL[("MySQL local")]
    Backend -->|HTTP loopback :5000| OCR["FastAPI + FastALPR + ONNX Runtime"]
    Admin["Navegador administrativo"] -->|HTTPS :8443| Backend
```

La aplicación de producción se ejecuta en Windows Server. Spring Boot entrega tanto los recursos estáticos compilados de Vue como la API. MySQL y el servicio OCR se ejecutan localmente y no requieren exposición a la red de usuarios.

## Componentes

| Componente | Tecnología | Responsabilidad |
|---|---|---|
| Frontend | Vue 3, Vite, Vue Router, Pinia | Interfaz administrativa y operativa; consume la API del mismo origen en producción. |
| Backend | Java 21, Spring Boot, Spring Security, JPA | API, autenticación JWT, autorización por rol e integración con MySQL y OCR. |
| OCR | Python, FastAPI, FastALPR, OpenCV, ONNX Runtime | Analiza imágenes JPEG/PNG y devuelve la lectura de placa y metadatos de detección. |
| Persistencia | MySQL | Almacena usuarios, catálogos y registros del sistema. |
| Servicios de Windows | WinSW | Ejecuta `CavOcrService` y `CavBackendService` como servicios automáticos. |

El frontend, el build integrado y los scripts Windows están en [2402015-crypto/cav-frontend](https://github.com/2402015-crypto/cav-frontend). El código fuente del backend Java y el servicio OCR están en [2402015-crypto/cav-backend](https://github.com/2402015-crypto/cav-backend).

## Flujo de operación

La aplicación recibe la operación desde el navegador; el backend aplica autenticación/autorización y persiste los cambios. Para una captura, el frontend envía la imagen al backend, que la transmite al servicio OCR y guarda el intento de reconocimiento.

### Arquitectura de componentes

```mermaid
flowchart TB
    subgraph Frontend["Frontend incluido en el JAR"]
        Router["Vue Router"]
        Views["Vistas administrativa y operativa"]
        Services["Servicios Axios"]
        Store["Pinia: autenticación y datos"]
        Router --> Views
        Views --> Services
        Store --> Services
    end
    subgraph Backend["Backend Spring Boot"]
        Security["Spring Security"]
        Controllers["Controladores REST"]
        Domain["Servicios, repositorios y entidades"]
        Security --> Controllers --> Domain
    end
    Services -->|HTTPS same-origin /api| Security
    Domain --> MySQL[("MySQL")]
    Domain -->|HTTP local| OCR["FastAPI / FastALPR"]
```

### Flujo OCR

```mermaid
sequenceDiagram
    actor Operador
    participant UI as Frontend Vue
    participant API as Backend Spring Boot
    participant OCR as FastAPI / FastALPR
    participant DB as MySQL
    Operador->>UI: Captura la placa
    UI->>API: POST /api/ocr/recognize (multipart)
    API->>OCR: POST /v1/ocr/recognize (JPEG/PNG)
    OCR-->>API: Resultado, confianza y duración
    API->>DB: Guarda intento OCR
    API-->>UI: Resultado de reconocimiento
    UI-->>Operador: Muestra placa o resultado no detectado
```

### Flujo de inicio de sesión JWT

```mermaid
sequenceDiagram
    actor Usuario
    participant UI as Frontend Vue
    participant API as Backend Spring Boot
    participant DB as MySQL
    Usuario->>UI: Envía usuario y contraseña
    UI->>API: POST /api/auth/login
    API->>DB: Busca usuario y valida estado
    API->>API: Comprueba contraseña y firma JWT
    API-->>UI: JWT y datos básicos del usuario
    UI->>UI: Guarda sesión en localStorage
    UI->>API: Solicitud protegida con Bearer JWT
    API->>API: Valida firma, vencimiento y rol
    API-->>UI: Respuesta autorizada o 401/403
```

El cierre de sesión elimina el token del almacenamiento del navegador. La expiración predeterminada del token es de 480 minutos y se configura en el backend.

## Requisitos

### Compilación

- Node.js compatible con el rango definido en `cav-frontend/package.json` y npm.
- JDK 21.
- Maven Wrapper incluido en el repositorio backend.
- Acceso a los registros de paquetes durante la primera instalación de dependencias.

### Ejecución en Windows Server

- Windows Server x64 con privilegios administrativos para instalar servicios y configurar firewall.
- Java 21.
- MySQL local escuchando en `127.0.0.1:3307`.
- Python 3.11 o posterior x64 y Python Launcher para instalar el OCR.
- Certificado PKCS12 válido para HTTPS.
- WinSW x64, descargado y verificado por el instalador.

## Despliegue

La compilación integrada se ejecuta desde la raíz de `cav-frontend`:

```powershell
.\build-cav.ps1
```

El script compila Vue, ejecuta `mvnw clean verify` y produce `cav-backend/backend-cav/target/cav.jar`, que contiene los archivos estáticos del frontend. En el servidor, el despliegue actual se organiza en `C:\Servicios\CAV`; sus scripts de instalación, inicio, validación, reinicio y detención están en `cav-frontend/deploy/windows`.

Los servicios desplegados usan HTTPS en 8443, MySQL en loopback 3307 y OCR en loopback 5000. Solo HTTPS debe ser accesible desde la red de operación, sujeto a las reglas de firewall y al certificado instalado. Los pasos de configuración están en el README del backend.

## Infraestructura

```text
C:\Servicios\CAV\
├── cav.jar
├── cav-keystore.p12
├── .env.production
├── CavBackendService.exe / CavBackendService.xml
├── CavOcrService.exe / CavOcrService.xml
├── ocr-service\
│   ├── app.py
│   ├── requirements_python.txt
│   └── .venv\
└── logs\
```

Los archivos de servicio y entorno los genera o utiliza el instalador de `deploy/windows`. Los valores sensibles no forman parte del artefacto JAR. La topología productiva no incluye contenedores, Kubernetes ni un proxy inverso configurado en los repositorios.

## Seguridad

- Producción activa TLS en Spring Boot y valida el keystore PKCS12 al iniciar.
- `JWT_SECRET`, credenciales MySQL y contraseña del keystore se suministran como configuración externa; no deben incluirse en Git ni en el frontend.
- El usuario MySQL de aplicación es distinto de `root` y recibe permisos DML sobre `cav.*` según la plantilla SQL de despliegue.
- MySQL y OCR se enlazan a loopback en la configuración de producción; no publicar los puertos 3307 ni 5000.
- La verificación de HTTPS de `check-cav.ps1` mantiene la validación normal del certificado.
- El script de instalación limita las ACL de `.env.production` y de los XML de WinSW a SYSTEM y Administradores.
- El certificado utilizado por los clientes debe ser confiable y contener el nombre DNS/IP de acceso en su SAN.
- La migración `V2__sprint_3_auth_users.sql` incluye un usuario semilla de pruebas; esa cuenta debe quedar deshabilitada o sustituida antes del uso productivo.

## Respaldo

El respaldo de datos se realiza con `mysqldump` y una cuenta específica de respaldo. La guía de backend incluye un ejemplo con `--single-transaction`, rutinas, triggers y eventos. Los dumps y las copias del keystore/configuración requieren almacenamiento con acceso restringido y política de retención fuera del repositorio.

## Restauración

Restaurar un dump en una base aislada antes de aplicarlo a producción. Para una restauración productiva, detener `CavBackendService`, comprobar el nombre de la base destino, restaurar con una cuenta DBA, verificar permisos y reiniciar el backend. `cav.sql` es el script de inicialización del esquema; no sustituye un respaldo operacional de los datos vigentes.

## Monitoreo

- `check-cav.ps1` verifica servicios Windows, OCR `/health`, listener HTTPS, health de Spring/MySQL, frontend empaquetado y, si se proporcionan credenciales CAV, login JWT y dashboard.
- Spring expone health e info; el perfil de producción oculta los detalles de salud.
- El log de aplicación se configura mediante `LOG_FILE` y rota por tamaño y antigüedad.
- WinSW guarda la salida de los servicios bajo `C:\Servicios\CAV\logs`.
- La instancia OCR también dispone de `GET /health`; el puerto permanece local.

## Versionado

Las versiones declaradas actualmente son `0.0.0` en el paquete privado del frontend, `0.0.1-SNAPSHOT` en Maven y `1.0.0` en los metadatos de FastAPI. No se encontró una política de versiones o publicación de releases definida en los manifiestos.

## Contacto técnico

Desarrollador de software, Bryan Martinez Jimenez.
## Índice documental

El índice de documentos, alcance y ubicación por repositorio está en [docs/README.md](docs/README.md). La guía [README-PWA.md](README-PWA.md) documenta instalación, caché y actualizaciones de la PWA; [docs/pwa-audit.md](docs/pwa-audit.md) conserva el diagnóstico previo a la integración. El proceso de [build y despliegue en Windows Server](docs/server-deployment.md) detalla cómo trasladar cambios desde desarrollo al servidor. La guía del [frontend](docs/frontend/README.md) y las guías de [backend](https://github.com/2402015-crypto/cav-backend/blob/main/README.md) y [OCR](https://github.com/2402015-crypto/cav-backend/blob/main/ocr-service/README.md) complementan ese procedimiento.
