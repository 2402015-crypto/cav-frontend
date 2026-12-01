# Configuration & Externalized Settings Inventory

The project has configuration sources in the Vue build, Spring Boot runtime and the separate Python OCR process. Production secrets are expected from the Windows service environment; no external secret manager or configuration server is currently configured.

## Configuration Sources

| Source | Type | Path/Location | Notes |
|---|---|---|---|
| Maven project | Build/runtime packaging | `cav-backend/backend-cav/pom.xml` | Java 21, Spring Boot 4.1.1, JAR final name `cav`, and optional external `frontend.dist.dir` resource directory. |
| Maven Wrapper | Build tool | `cav-backend/backend-cav/.mvn/wrapper/maven-wrapper.properties` | Maven 3.9.16; wrapper may download Maven and dependencies. |
| Spring base settings | Runtime | `cav-backend/backend-cav/src/main/resources/application.properties` | Profile default is `prod`; shared values and environment placeholders. |
| Spring dev profile | Runtime | `cav-backend/backend-cav/src/main/resources/application-dev.properties` | Local development logging and exact localhost CORS defaults. |
| Spring production profile | Runtime | `cav-backend/backend-cav/src/main/resources/application-prod.properties` | Required DB/JWT/TLS settings, production logging, no Flyway, no Swagger. |
| Spring test profile | Runtime/test | `cav-backend/backend-cav/src/main/resources/application-test.properties` | H2 in-memory database, schema create/drop and test JWT. |
| Backend environment template | Development only | `cav-backend/backend-cav/.env.example` | Imported by the local `run-cav.ps1`; Spring Boot itself does not load `.env`. Contains placeholders, not production credentials. |
| Frontend build | Build | `cav-frontend/package.json`, `vite.config.js`, `.env.example` | Vite modes consume `VITE_*`; default API base is relative `/api`; dev proxy targets backend port 8080. |
| Frontend static manifest | Build/PWA | `cav-frontend/public/manifest.webmanifest`, `vite.config.js`, `index.html` | VitePWA generates the manifest; theme is `#ffffff`, background is `#f4f7f9`, start URL is `/`. |
| OCR requirements | Python runtime | `cav-backend/ocr-service/requirements_python.txt` | Direct dependencies pinned; `requirements.txt` delegates to this file. |
| OCR service/launcher | Python runtime | `cav-backend/ocr-service/app.py`, `run-ocr.ps1` | FastAPI app; launcher defaults to `127.0.0.1:5000` and accepts host/port parameters. |
| Development orchestrator | Local development | `C:\Sistemas\CAV\run-cav.ps1` | Loads backend `.env`, starts OCR, Maven dev server and Vite. Not a production service manager. |
| External configuration/secrets | Runtime | Windows account/system environment | `DB_PASSWORD`, `JWT_SECRET`, TLS keystore password and other values. No Vault/Key Vault/config server detected. |
| Container/orchestration | N/A | None detected | No Docker Compose, Kubernetes, ConfigMap or Secret resource is part of the deployment. |

## Build Profiles

| Profile | Activation | Purpose | Key Dependencies/Plugins |
|---|---|---|---|
| Maven default | No Maven profile declared | Builds Spring Boot executable JAR and tests | Spring Boot Maven plugin; Java 21; resources copy the frontend `dist` tree under `static/`. |
| Frontend development | `npm run dev` | Vite dev server and backend proxy | Vite 8, Vue 3, Vite Vue plugin and devtools. `VITE_DEV_API_TARGET` controls proxy target. |
| Frontend production build | `npm run build` or `build-cav.ps1` | Minified static Vue/PWA output | Vite production mode; `VITE_API_URL` may be baked into the client. Keep it empty/relative for same-origin production. |
| Integrated release | `.\build-cav.ps1` | Build Vue, run `mvnw clean verify`, and create `target/cav.jar` | Requires Node/npm and JDK 21 on the build machine; no Node required on the application server. |

There are no Maven `<profiles>` in the POM. The frontend build is configured by Vite modes and environment variables, not Maven profiles.

## Runtime Profiles

| Profile | Activation Method | Config Files | Key Overrides |
|---|---|---|---|
| `prod` | Default via `spring.profiles.default=prod`; may be set explicitly using `SPRING_PROFILES_ACTIVE=prod` | `application.properties`, `application-prod.properties` | DB/JWT/TLS values required; Hibernate validates schema; Flyway and Swagger disabled; INFO logging; file logs. |
| `dev` | `SPRING_PROFILES_ACTIVE=dev`; the local `run-cav.ps1` passes `-Dspring-boot.run.profiles=dev` | `application.properties`, `application-dev.properties` | Local MySQL defaults, local CORS origins, debug package logging. |
| `test` | `@ActiveProfiles("test")` in backend tests | `application.properties`, `application-test.properties` | H2 memory DB, `create-drop`, Flyway disabled, test-only JWT value and localhost CORS. |

Only one of these profiles should be selected for an application process. Do not copy test settings into production.

## Properties Inventory

### Spring Boot service

| Property Key | Default | Profiles | Source |
|---|---|---|---|
| `spring.application.name` | `backend-cav` | All | `application.properties` |
| `spring.profiles.default` | `prod` | All | `application.properties` |
| `server.port` | `8080` base/dev; `8443` prod | `SERVER_PORT` can override | Base and prod properties |
| `server.address` | `0.0.0.0` | All | `SERVER_ADDRESS` |
| `server.servlet.context-path` | `/` | All | Base properties |
| `server.ssl.enabled` | `true` in prod | Prod | `SERVER_SSL_ENABLED` |
| `server.ssl.key-store` | Required in prod | Prod | `SERVER_SSL_KEY_STORE` |
| `server.ssl.key-store-password` | Required in prod | Prod | `SERVER_SSL_KEY_STORE_PASSWORD` |
| `server.ssl.key-store-type` | `PKCS12` | Prod | `SERVER_SSL_KEY_STORE_TYPE` |
| `server.ssl.key-alias` | Required in prod | Prod | `SERVER_SSL_KEY_ALIAS` |
| `spring.datasource.url` | Local MySQL base/dev; required in prod | All | `DB_URL`; test replaces with H2 |
| `spring.datasource.username` | `root` base/dev; required in prod | All | `DB_USERNAME`; test uses `sa` |
| `spring.datasource.password` | Empty base/dev; required in prod | All | `DB_PASSWORD`; test is empty |
| `spring.datasource.driver-class-name` | `com.mysql.cj.jdbc.Driver` | Base/prod/dev | Base properties; test changes to H2 |
| `spring.jpa.open-in-view` | `false` | All | Base properties |
| `spring.jpa.hibernate.ddl-auto` | `validate` | Base/dev/prod; `create-drop` test | Profile properties |
| `spring.jpa.show-sql` | `false` base/prod; `true` dev | All | Profile properties |
| `spring.jpa.properties.hibernate.format_sql` | `true` base; `false` prod | All | Profile properties |
| `spring.jpa.properties.hibernate.jdbc.time_zone` | `America/Cancun` | All | `APP_TIME_ZONE` |
| `spring.jpa.database-platform` | Not explicitly set except `org.hibernate.dialect.H2Dialect` in test | Test | Test properties |
| `spring.flyway.enabled` | `false` | All | `FLYWAY_ENABLED` base; explicitly false in prod/test |
| `spring.flyway.baseline-on-migrate` | `true` | Base | Base properties |
| `spring.flyway.locations` | `classpath:db/migration` | Base | Base properties |
| `app.cors.allowed-origins` | Empty base/prod; localhost dev | All | `CORS_ALLOWED_ORIGINS`; no wildcard appended |
| `app.jwt.secret` | Empty base; required prod | All | `JWT_SECRET`; test uses a test-only literal |
| `app.jwt.expiration-minutes` | `480` | All | `JWT_EXPIRATION_MINUTES`; test overrides to 30 |
| `app.time-zone` | `America/Cancun` | All | `APP_TIME_ZONE` |
| `app.ocr.base-url` | `http://127.0.0.1:5000` prod | All | `OCR_BASE_URL` |
| `app.ocr.connect-timeout-ms` | `2000` | All | `OCR_CONNECT_TIMEOUT_MS` |
| `app.ocr.read-timeout-ms` | `30000` | All | `OCR_READ_TIMEOUT_MS`; used as HTTP request timeout |
| `spring.servlet.multipart.max-file-size` | `10MB` prod | Prod | Profile constant |
| `spring.servlet.multipart.max-request-size` | `10MB` prod | Prod | Profile constant |
| `server.error.whitelabel.enabled` | `false` prod | Prod | Production profile |
| `management.endpoints.web.exposure.include` | `health,info` | All | Base/prod |
| `management.endpoint.health.probes.enabled` | `true` | All | Base/prod |
| `management.endpoint.health.show-details` | `never` | Prod | Production profile |
| `springdoc.api-docs.enabled` / `springdoc.swagger-ui.enabled` | `false` prod | Prod | Production profile |
| `springdoc.api-docs.path` | `/v3/api-docs` | Base | Base properties |
| `springdoc.swagger-ui.path` | `/swagger-ui.html` | Base | Base properties |
| `springdoc.swagger-ui.operations-sorter` | `method` | Base | Base properties |
| `logging.file.name` | `logs/cav.log` prod | Prod | `LOG_FILE` |
| `logging.level.root` | `INFO` prod | Prod | `LOG_LEVEL` |
| `logging.level.mx.hotel.backend_cav` | `INFO` prod; `DEBUG` dev | All | `APP_LOG_LEVEL` prod |
| `logging.logback.rollingpolicy.max-file-size` | `20MB` prod | Prod | `LOG_MAX_FILE_SIZE` |
| `logging.logback.rollingpolicy.max-history` | `30` prod | Prod | `LOG_MAX_HISTORY` |
| `logging.logback.rollingpolicy.total-size-cap` | `1GB` prod | Prod | `LOG_TOTAL_SIZE_CAP` |
| `server.error.include-message` / `server.error.include-stacktrace` | `never` prod | Prod | Production profile |

`SPRING_PROFILES_ACTIVE`, `SERVER_*`, DB/JWT/OCR/logging values are OS environment inputs. `application.properties` defaults are not secrets; production uses required placeholders for DB and JWT/TLS values.

### Vue frontend

| Property Key | Default | Profiles | Source |
|---|---|---|---|
| `VITE_API_URL` | `/api` fallback; blank in `.env.example` | Build-time dev/prod | `src/services/api/http.js`, `.env.example` |
| `VITE_API_TIMEOUT` | `10000` ms | Build-time | HTTP client |
| `VITE_DEV_API_TARGET` | `http://localhost:8080` | Dev only | `.env.example`, Vite proxy |
| `BASE_URL` | `/` | Build-time | Vite; used by Vue Router history |
| PWA manifest theme/background/start URL | `#ffffff` / `#f4f7f9` / `/` | Production build | VitePWA config |

Do not put credentials in any `VITE_*` setting; values are embedded into the browser bundle.

### OCR service

| Property Key | Default | Profiles | Source |
|---|---|---|---|
| OCR listen host | `127.0.0.1` | Runtime argument | `run-ocr.ps1 -HostAddress` |
| OCR listen port | `5000` | Runtime argument | `run-ocr.ps1 -Port` |
| Model/backend | FastALPR default model, ONNX Runtime CPU | Runtime | `app.py` and pinned requirements |
| Upload bytes | Raw request body; no multipart parser used by FastAPI route | Runtime | `app.py` |

## Startup Parameters & Resource Requirements

| Service | JVM/Runtime Options | Memory | Instance Count |
|---|---|---|---|
| Spring Boot JAR | No `-Xms`/`-Xmx` is currently encoded. Start with `java -jar cav.jar`; tune heap based on measured load. | No enforced limit in repo; capacity values in `requerimientos_cav.md` are estimates. | One instance assumed; no cluster/session replication config found. |
| OCR | `.venv\Scripts\python.exe -m uvicorn app:app --host 127.0.0.1 --port 5000` | Not limited in repo; ONNX model and image buffers use process RAM. | One local instance assumed. |
| MySQL | Windows service defaults; no connection pool/resource overrides detected. | Not limited by repository. | One database instance assumed. |
| Vue | Static files in JAR, no Node runtime process in prod. | Served by Spring Boot. | Same instance as backend. |

## Startup Dependency Chain

1. MySQL service must be ready and schema restored.
2. The OCR Python environment and model cache must be ready for OCR features; the launcher has no readiness wait or automatic restart mechanism.
3. Spring Boot connects to MySQL during startup. No explicit wait-for-MySQL mechanism is configured; OCR is called at request time and is not required for Spring startup.
4. Vue is served from the JAR and needs no separate runtime after packaging.
5. Client browsers connect over trusted HTTPS for camera capture. No production service readiness automation is currently configured beyond health endpoints and a Windows launcher script.

## Secrets & Sensitive Configuration

| Secret Reference | Type | Storage (masked) |
|---|---|---|
| `DB_PASSWORD` | MySQL application credential | Windows service environment/secret workflow; never commit value |
| `JWT_SECRET` | Token signing key | Windows service environment/secret workflow; unique random key, never commit |
| `SERVER_SSL_KEY_STORE_PASSWORD` | TLS keystore secret | Protected Windows environment/config ACL |
| `SERVER_SSL_KEY_STORE` | TLS private-key store | PKCS12 file under restricted `C:\CAV\config` |
| Database user | Account/privilege | Dedicated MySQL user with DML-only access to `cav` |
| Test seed account | Default/test credential | Present in development migration; rotate/disable before production; value intentionally not reproduced here |

### Secrets Provisioning Workflow

The current deployment has no Vault or cloud secret store. A Windows administrator provisions environment values for the dedicated service account, protects the keystore and config ACLs, then starts the scheduled tasks. Java reads Spring Boot variables; OCR runs from its local virtual environment and does not receive database/JWT secrets. Rotate values through the service account configuration, restart the affected process and verify logs without printing secret contents.

## Feature Flags

| Flag Name | Default | Controlled By |
|---|---|---|
| Spring runtime profile | `prod` | `SPRING_PROFILES_ACTIVE` |
| Flyway | Disabled in prod | `FLYWAY_ENABLED`; prod profile enforces false |
| Frontend API origin | Relative `/api` | Build-time `VITE_API_URL` |
| OCR bind address/port | `127.0.0.1:5000` | `run-ocr.ps1` parameters |
| OCR GPU provider | Not selected by app configuration; CPU provider observed | ONNX Runtime installation/model environment |
| Feature-flag framework | None detected | N/A |

## Framework & Runtime Versions

| Component | Version | Source |
|---|---|---|
| Spring Boot | 4.1.1 | Backend POM parent |
| Springdoc OpenAPI | 3.0.0 | Backend POM |
| Java target | 21 | Backend POM |
| Maven Wrapper | 3.9.16 | `.mvn/wrapper/maven-wrapper.properties` |
| MySQL schema target | MySQL 8 | `cav.sql` header and backend install guide |
| Vue | `^3.5.42` | Frontend `package.json` |
| Vue Router | `^5.3.1` | Frontend `package.json` |
| Vite | `^8.2.2` (build observed 8.3.1) | Frontend `package.json` / build |
| Node.js build engine | `^22.18.0 || >=24.12.0` | Frontend `package.json` |
| Python | Minimum 3.11 for pinned ONNX Runtime; local OCR environment 3.14.7 | Python metadata and environment |
| FastALPR | 0.4.0 | `requirements_python.txt` |
| ONNX Runtime | 1.31.1 | `requirements_python.txt` |
| OpenCV headless | 5.0.0.93 | `requirements_python.txt` |
| FastAPI | 0.162.0 | `requirements_python.txt` |
| Uvicorn | 0.54.0 | `requirements_python.txt` |
| MySQL Connector/J | Managed by Spring Boot dependency management | Backend POM runtime dependency |

> Note: The inventory reflects repository configuration and this development environment. Windows Server, MySQL server connectivity, browser downloads and production TLS must still be validated on the target server.
