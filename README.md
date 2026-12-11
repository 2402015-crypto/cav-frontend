# Control de Acceso Vehicular (CAV)

CAV es una aplicación web para registrar y consultar accesos vehiculares. La interfaz incluye las áreas administrativa y operativa; los servicios de aplicación y persistencia se ejecutan en componentes separados.

## Arquitectura

```mermaid
flowchart LR
    Browser["Navegador"]
    Frontend["Frontend Vue"]
    Backend["API Spring Boot"]
    Database[("MySQL")]
    OCR["Servicio OCR"]

    Browser --> Frontend
    Frontend -->|HTTPS /api| Backend
    Backend --> Database
    Backend -->|Red local| OCR
```

En producción, el frontend compilado se incluye en el JAR de Spring Boot y se sirve desde el mismo origen que la API. El servicio OCR procesa las capturas enviadas por la aplicación mediante el backend.

| Componente | Tecnología | Ubicación |
|---|---|---|
| Interfaz web | Vue 3, Vite, Vue Router y Pinia | Este repositorio |
| API y aplicación | Java 21 y Spring Boot | Repositorio `cav-backend` |
| Reconocimiento de placas | Python, FastAPI y FastALPR | `ocr-service` en `cav-backend` |
| Persistencia | MySQL | Servicio utilizado por el backend |

## Áreas de la aplicación

- **Operativa:** registro de entradas y salidas, vehículos activos e historial de accesos.
- **Administración:** dashboard, vehículos activos, visitas de empresas, usuarios, bitácora, historial y catálogos.
- **PWA:** instalación desde un origen HTTPS y actualización de recursos estáticos mediante un service worker.

## Desarrollo y compilación

Se requiere Node.js dentro del rango declarado en `package.json`. Para desarrollo y pruebas:

```powershell
npm ci
npm test
npm run dev
```

El build del frontend se genera en `dist/`:

```powershell
npm run build
```

La compilación integrada ejecuta el build de Vue y `mvnw clean verify` en el repositorio backend hermano. Requiere JDK 21:

```powershell
.\build-cav.ps1
```

## Documentación

- [Frontend: arquitectura y desarrollo](docs/frontend/README.md)
- [PWA: manifest, instalación y actualizaciones](README-PWA.md)
- [Índice de documentación](docs/README.md)
- [Build y despliegue en Windows Server](docs/server-deployment.md)
- [Servicios de API del frontend](src/services/api/README.md)
- [Backend Spring Boot](https://github.com/2402015-crypto/cav-backend/blob/main/README.md)
- [Servicio OCR](https://github.com/2402015-crypto/cav-backend/blob/main/ocr-service/README.md)
