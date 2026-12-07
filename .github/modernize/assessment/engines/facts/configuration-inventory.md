# Configuration & Externalized Settings Inventory

The repositories configure Vue at build time, Spring Boot through runtime profiles and environment placeholders, and OCR through pinned Python dependencies and process arguments. Production secrets are provisioned from a local environment file into WinSW service configuration; no external secret manager or configuration server is configured.

## Configuration Sources

| Source | Type | Path/Location | Notes |
|---|---|---|---|
| Maven project | Build and packaging | `cav-backend/backend-cav/pom.xml` | Java 21, Spring Boot 4.1.1, executable JAR `cav.jar`, frontend resource directory configurable with `frontend.dist.dir`. |
| Maven Wrapper | Build tool | `cav-backend/backend-cav/.mvn/wrapper/maven-wrapper.properties` | Maven Wrapper distribution version 3.9.16. |
| Spring common settings | Runtime | `cav-backend/backend-cav/src/main/resources/application.properties` | Default profile `prod`; shared datasource, JPA, Flyway, Actuator, JWT and OCR properties. |
| Spring development profile | Runtime | `cav-backend/backend-cav/src/main/resources/application-dev.properties` | Debug package logging, SQL display and local CORS origins. |
| Spring production profile | Runtime | `cav-backend/backend-cav/src/main/resources/application-prod.properties` | Required MySQL/JWT/TLS settings; Flyway and Springdoc disabled. |
| Spring test profile | Test runtime | `cav-backend/backend-cav/src/main/resources/application-test.properties` | H2 in-memory database, `create-drop`, test-only JWT value. |
| Backend environment template | Local development | `cav-backend/backend-cav/.env.example` | Imported by the workspace `run-cav.ps1`; Spring Boot does not load `.env` directly. |
| Frontend environment templates | Build time | `cav-frontend/.env.example`, `cav-frontend/.env.production.example` | Vite inputs; values prefixed `VITE_` are embedded in client assets. |
| Windows production template | Deployment | `cav-frontend/deploy/windows/.env.production.example` | Input template for the deployment `.env.production`; contains placeholders, not actual secrets. |
| MySQL application-user template | Database setup | `cav-frontend/deploy/windows/cav-app-user.sql.example` | Placeholder password; grants DML privileges on `cav.*`. |
| Windows service scripts | Deployment/runtime | `cav-frontend/deploy/windows/*.ps1` | Installs, starts, stops, restarts, checks and removes WinSW services. |
| Local development orchestrator | Local development | `C:\Sistemas\CAV\run-cav.ps1` | Present in the current workspace outside both Git repositories; imports backend `.env`, starts OCR, Spring Boot and Vite. |
| Python dependency manifests | OCR runtime | `cav-backend/ocr-service/requirements.txt`, `requirements_python.txt` | `requirements.txt` delegates to the pinned direct dependencies in `requirements_python.txt`. |
| OCR application and launcher | OCR runtime | `cav-backend/ocr-service/app.py`, `run-ocr.ps1` | FastAPI app; host and port are launcher arguments, not environment variables. |
| Flyway migration scripts | Database migration source | `cav-backend/backend-cav/src/main/resources/db/migration/` | V1 and V2 scripts are packaged; Flyway is disabled in production. |
| Production configuration file | Deployment runtime | `C:\Servicios\CAV\.env.production` | Read by the Windows installer and serialized into `CavBackendService.xml`; the real file is not versioned. |
| Secret manager/configuration server | N/A | None detected | No Vault, Key Vault, Spring Cloud Config, AWS Secrets Manager, Docker or Kubernetes configuration found. |

## Build Profiles

| Profile | Activation | Purpose | Key Dependencies/Plugins |
|---|---|---|---|
| Maven default | No Maven `<profiles>` are declared | Compile, test and package the backend executable JAR | Spring Boot Maven plugin; Java 21; resources include `${frontend.dist.dir}` under `static/`. |
| Frontend development | `npm run dev` | Run Vite with a proxy for `/api` | Vite 8, Vue 3, Vue plugin and Vue DevTools. Proxy destination uses `VITE_DEV_API_TARGET`. |
| Frontend production build | `npm run build` | Create optimized static frontend assets and PWA resources | Vite production mode; `VITE_API_URL` may be embedded. |
| Integrated application build | `.\build-cav.ps1` from `cav-frontend` | Build Vue, execute `mvnw clean verify`, package static assets in `cav.jar` | Requires npm and JDK 21 on the build machine. |
| Frontend preview | `npm run preview` | Serve the generated `dist/` build for local review | Vite preview server. |
| Frontend tests | `npm test` | Run Node.js built-in test runner | `node --test`. |

## Runtime Profiles

| Profile | Activation Method | Config Files | Key Overrides |
|---|---|---|---|
| `prod` | Default from `spring.profiles.default=prod`; WinSW environment explicitly sets `SPRING_PROFILES_ACTIVE=prod` | `application.properties`, `application-prod.properties` | TLS on, port 8443, external MySQL/JWT/keystore inputs, Hibernate schema validation, Flyway and Springdoc disabled, file logging. |
| `dev` | Local `run-cav.ps1` invokes Maven with `-Dspring-boot.run.profiles=dev`; `.env.example` also declares `SPRING_PROFILES_ACTIVE=dev` | `application.properties`, `application-dev.properties` | Port 8080, development MySQL defaults, local CORS, SQL display and DEBUG package logging. |
| `test` | Selected by backend test configuration | `application.properties`, `application-test.properties` | H2 in-memory datasource, `create-drop`, Flyway disabled, test-only signing key and 30-minute token duration. |

`prod`, `dev` and `test` are Spring runtime profiles. There are no Maven build profiles in the POM. Do not transfer the test profile's fixed JWT value or seeded test account to production.

## Properties Inventory

### Spring Boot backend

| Property Key | Default | Profiles | Source |
|---|---|---|---|
| `spring.application.name` | `backend-cav` | All | `application.properties` |
| `spring.profiles.default` | `prod` | All | `application.properties` |
| `server.port` | `8080`; `8443` in prod | All | `SERVER_PORT` |
| `server.address` | `0.0.0.0` | All | `SERVER_ADDRESS` |
| `server.servlet.context-path` | `/` | All | `application.properties` |
| `server.ssl.enabled` | `true` | Prod | `SERVER_SSL_ENABLED` |
| `server.ssl.key-store` | `file:C:/Servicios/CAV/cav-keystore.p12` | Prod | `SERVER_SSL_KEY_STORE` |
| `server.ssl.key-store-password` | Required | Prod | `SERVER_SSL_KEY_STORE_PASSWORD` |
| `server.ssl.key-store-type` | `PKCS12` | Prod | `SERVER_SSL_KEY_STORE_TYPE` |
| `server.ssl.key-alias` | `cav` | Prod | `SERVER_SSL_KEY_ALIAS` |
| `server.ssl.enabled-protocols` | `TLSv1.2,TLSv1.3` | Prod | `application-prod.properties` |
| `spring.datasource.url` | Local MySQL JDBC URL on port `3307` | Base/dev; required in prod | `DB_URL`; H2 replaces it in test |
| `spring.datasource.username` | `root` | Base/dev; required in prod | `DB_USERNAME`; test uses `sa` |
| `spring.datasource.password` | Empty | Base/dev; required in prod | `DB_PASSWORD`; test is empty |
| `spring.datasource.driver-class-name` | `com.mysql.cj.jdbc.Driver` | Base/dev/prod | `application.properties`; H2 driver in test |
| `spring.jpa.open-in-view` | `false` | All | `application.properties` |
| `spring.jpa.hibernate.ddl-auto` | `validate`; `create-drop` in test | All | Base/prod/dev; overridden by test |
| `spring.jpa.show-sql` | `false`; `true` in dev | All | Base and profile properties |
| `spring.jpa.properties.hibernate.format_sql` | `true`; `false` in prod | All | Base and production properties |
| `spring.jpa.properties.hibernate.jdbc.time_zone` | `America/Cancun` | All | `APP_TIME_ZONE` |
| `spring.jpa.database-platform` | Not explicitly set; H2 dialect in test | Test | `application-test.properties` |
| `spring.flyway.enabled` | `false` | All | `FLYWAY_ENABLED`; prod/test set false explicitly |
| `spring.flyway.baseline-on-migrate` | `true` | Base | `application.properties` |
| `spring.flyway.locations` | `classpath:db/migration` | Base | `application.properties` |
| `app.cors.allowed-origins` | Empty; localhost origins in dev | All | `CORS_ALLOWED_ORIGINS` |
| `app.jwt.secret` | Empty in base; required in prod | All | `JWT_SECRET`; test uses a fixed test-only value |
| `app.jwt.expiration-minutes` | `480`; `30` in test | All | `JWT_EXPIRATION_MINUTES` |
| `app.time-zone` | `America/Cancun` | All | `APP_TIME_ZONE` |
| `app.ocr.base-url` | `http://localhost:5000`; `127.0.0.1` in prod | All | `OCR_BASE_URL` |
| `app.ocr.connect-timeout-ms` | `2000` | All | `OCR_CONNECT_TIMEOUT_MS` |
| `app.ocr.read-timeout-ms` | `30000` | All | `OCR_READ_TIMEOUT_MS` |
| `spring.servlet.multipart.max-file-size` | `10MB` | Prod | Production properties |
| `spring.servlet.multipart.max-request-size` | `10MB` | Prod | Production properties |
| `server.error.include-message` / `include-stacktrace` | `never` | Prod | Production properties |
| `server.error.whitelabel.enabled` | `false` | Prod | Production properties |
| `management.endpoints.web.exposure.include` | `health,info` | All | Base/prod properties |
| `management.endpoint.health.probes.enabled` | `true` | All | Base/prod properties |
| `management.endpoint.health.show-details` | `never` | Prod | Production properties |
| `springdoc.api-docs.path` | `/v3/api-docs` | Base | `application.properties` |
| `springdoc.swagger-ui.path` | `/swagger-ui.html` | Base | `application.properties` |
| `springdoc.swagger-ui.operations-sorter` | `method` | Base | `application.properties` |
| `springdoc.api-docs.enabled` / `springdoc.swagger-ui.enabled` | Disabled | Prod | Production properties |
| `logging.file.name` | `C:/Servicios/CAV/logs/cav.log` | Prod | `LOG_FILE` |
| `logging.level.root` | `INFO` | Prod | `LOG_LEVEL` |
| `logging.level.mx.hotel.backend_cav` | `DEBUG` dev; `INFO` prod | Profile-specific | `APP_LOG_LEVEL` in prod |
| `logging.logback.rollingpolicy.file-name-pattern` | Dated, indexed compressed file beside active log | Prod | `LOG_FILE` and production properties |
| `logging.logback.rollingpolicy.max-file-size` | `20MB` | Prod | `LOG_MAX_FILE_SIZE` |
| `logging.logback.rollingpolicy.max-history` | `30` | Prod | `LOG_MAX_HISTORY` |
| `logging.logback.rollingpolicy.total-size-cap` | `1GB` | Prod | `LOG_TOTAL_SIZE_CAP` |

### Vue frontend

| Property Key | Default | Profiles | Source |
|---|---|---|---|
| `VITE_API_URL` | `/api` client fallback; blank in development template | Build time | `.env.example`, `.env.production.example`, `src/services/api/http.js` |
| `VITE_API_TIMEOUT` | `10000` ms; OCR requests use at least `35000` ms | Build time | `.env.example`, Axios client and `entradas.js` |
| `VITE_DEV_API_TARGET` | `http://localhost:8080` | Dev only | `.env.example`, `vite.config.js` |
| `CAV_DEV_HTTPS` | Auto-detected from local certificate files; explicit `true`/`false` supported | Dev only | `vite.config.js` |
| `BASE_URL` | Vite default `/` | Build time | Vite; used by Vue Router |
| PWA manifest values | `#ffffff`, `#f4f7f9`, start URL `/` | Build time | `vite.config.js` |

No `VITE_*` setting is a secret store; its value is distributed in the client build.

### OCR service

| Property Key | Default | Profiles | Source |
|---|---|---|---|
| Uvicorn host | `127.0.0.1` | Runtime argument | `run-ocr.ps1`; production WinSW configuration |
| Uvicorn port | `5000` | Runtime argument | `run-ocr.ps1`; production WinSW configuration |
| Uvicorn workers | `1` | Production | `install-cav-services.ps1` |
| Image body maximum | `10 MiB` | All | `MAX_IMAGE_BYTES` in `app.py` |
| Image pixel maximum | `20,000,000` | All | `MAX_IMAGE_PIXELS` in `app.py` |
| OCR model/backend | FastALPR defaults with installed ONNX Runtime | All | `ALPR()` in `app.py`; pinned requirements |

## Startup Parameters & Resource Requirements

| Service | JVM/Runtime Options | Memory | Instance Count |
|---|---|---|---|
| Spring Boot (`CavBackendService`) | `java -jar cav.jar --spring.profiles.active=prod`; no configured `-Xms`/`-Xmx` | No repository-enforced limit | One service instance configured |
| OCR (`CavOcrService`) | Python virtual environment; `uvicorn app:app --host 127.0.0.1 --port 5000 --workers 1` | No repository-enforced limit | One worker/service instance |
| MySQL | Windows service discovered by installer; no repository JVM/runtime tuning | Configured outside the repositories | One local instance assumed |
| Frontend | Static resources in backend JAR; no production Node process | Served by Spring Boot | Bundled with backend instance |
| Local development | Workspace `run-cav.ps1` starts Maven dev profile, Uvicorn and Vite | No limits configured | One process per component |

No CPU, memory, container limits or JVM heap settings are declared in the deployment files.

## Startup Dependency Chain

1. The installer locates the local MySQL Windows service, sets it to automatic, starts it if needed and checks TCP `127.0.0.1:3307`.
2. The schema and application database account must already exist; production Hibernate validates rather than creates the schema.
3. The installer creates/updates the Python virtual environment and installs the pinned OCR dependencies. It registers and starts `CavOcrService` before `CavBackendService`.
4. `CavBackendService` declares a WinSW dependency on the detected MySQL service. No WinSW dependency on OCR is configured; OCR is called during requests and does not gate Spring startup.
5. Vue is served from the JAR; it has no separate production process.
6. `check-cav.ps1` checks OCR health, backend HTTPS/Actuator health, bundled frontend and optional JWT/dashboard flow. The backend service's `Running` status alone is not proof that Spring has completed startup.

The installer checks Windows service status with a timeout and MySQL TCP readiness. It does not configure a separate OCR readiness wait before starting Spring. Spring actuator health reports datasource readiness; OCR health is checked by the deployment validation script.

## Secrets & Sensitive Configuration

| Secret Reference | Type | Storage (masked) |
|---|---|---|
| `DB_PASSWORD` | MySQL application credential | Local `.env.production`, then WinSW environment XML; value masked and excluded from this document |
| `JWT_SECRET` | HMAC signing secret | Local `.env.production`, then WinSW environment XML; Base64, minimum 32 decoded bytes |
| `SERVER_SSL_KEY_STORE_PASSWORD` | PKCS12 password | Local `.env.production`, then WinSW environment XML |
| `SERVER_SSL_KEY_STORE` | TLS private-key store | PKCS12 file under `C:\Servicios\CAV\`; access must be restricted |
| WinSW service environment | Contains production configuration and secrets | XML under `C:\Servicios\CAV`; installer ACLs grant SYSTEM and Administrators full control |
| MySQL application account | Database identity | `cav_app`; grants are limited to SELECT/INSERT/UPDATE/DELETE on `cav.*` |
| Test JWT key | Test-only value | Fixed value in `application-test.properties`; not reproduced here |
| Migration test user | Seed account | `V2__sprint_3_auth_users.sql`; do not leave active for production |

### Secrets Provisioning Workflow

An administrator prepares `C:\Servicios\CAV\.env.production` from the versioned example and supplies locally generated secrets. The installer validates the MySQL account, Base64 JWT size, keystore/alias and deployment paths. It reads the file, creates WinSW environment entries in `CavBackendService.xml`, and restricts both the input file and service XML ACLs to SYSTEM and Administrators. Values in the XML are environment entries and are not encrypted by the repository workflow; there is no configured Vault/Key Vault integration. The generated XML does not declare a dedicated service account.

OCR receives no database or JWT secret. Java reads the generated WinSW environment. Secrets must be rotated by updating the protected deployment configuration and corresponding MySQL/keystore material, then reinstalling or updating service configuration and restarting the affected service.

## Feature Flags

| Flag Name | Default | Controlled By |
|---|---|---|
| Spring runtime profile | `prod` | `SPRING_PROFILES_ACTIVE`; default `spring.profiles.default` is `prod` |
| Flyway migration execution | Disabled by default and in prod | `FLYWAY_ENABLED` in base configuration; production property forces false |
| TLS in production | Enabled and required | `SERVER_SSL_ENABLED`; production SSL configuration fails if disabled |
| Frontend API base | Relative `/api` | Build-time `VITE_API_URL` |
| Vite local HTTPS | Detect local certificates unless overridden | `CAV_DEV_HTTPS` |
| OCR bind address/port | `127.0.0.1:5000` | Uvicorn arguments / `run-ocr.ps1` |
| Application feature-flag framework | None detected | N/A |

## Framework & Runtime Versions

| Component | Version | Source |
|---|---|---|
| Spring Boot | 4.1.1 | Backend POM parent |
| Java target | 21 | Backend POM |
| Maven Wrapper | 3.9.16 | `.mvn/wrapper/maven-wrapper.properties` |
| JJWT | 0.12.7 | Backend POM |
| Springdoc OpenAPI | 3.0.0 | Backend POM |
| MySQL server | No exact server version pinned by runtime configuration; `cav.sql` targets MySQL 8 | SQL header / runtime settings |
| Vue | `^3.5.42` | Frontend `package.json` |
| Vue Router | `^5.3.1` | Frontend `package.json` |
| Pinia | `^4.0.3` | Frontend `package.json` |
| Vite | `^8.2.2` | Frontend `package.json` |
| Node.js build engine | `^22.18.0 || >=24.12.0` | Frontend `package.json` |
| FastALPR | 0.4.0 | `requirements_python.txt` |
| ONNX Runtime | 1.31.1 | `requirements_python.txt` |
| OpenCV headless | 5.0.0.93 | `requirements_python.txt` |
| FastAPI | 0.162.0 | `requirements_python.txt` |
| Uvicorn | 0.54.0 | `requirements_python.txt` |
| Python | 3.11 or later | Windows installer validation and pinned dependencies |
| MySQL Connector/J | Managed by Spring Boot dependency management | Backend POM runtime dependency |

> Note: This inventory records repository configuration and the workspace deployment scripts. Server-specific Windows service state, installed runtime patch levels, MySQL grants, certificate trust and backup execution require verification on the target server.
