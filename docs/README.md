# Índice documental CAV

## Documentación principal

| Documento | Alcance | Repositorio |
|---|---|---|
| [Control de Acceso Vehicular (CAV)](../README.md) | Arquitectura, flujo de operación, infraestructura, seguridad, respaldo y monitoreo. | `cav-frontend` |
| [CAV Frontend](frontend/README.md) | Desarrollo, compilación, configuración e integración de Vue. | `cav-frontend` |
| [PWA CAV](../README-PWA.md) | Manifest, iconos, service worker, caché, instalación y actualizaciones. | `cav-frontend` |
| [Diagnóstico PWA previo](pwa-audit.md) | Hallazgos documentados antes de integrar los recursos generados. | `cav-frontend` |
| [Diagnóstico PWA en producción](pwa-production-diagnostic.md) | Inspección del manifest, recursos, service worker y certificado TLS activo de `cav.hotel.local`. | `cav-frontend` |
| [Cambios y despliegue en Windows Server](server-deployment.md) | Build en desarrollo, transferencia de artefactos, preparación inicial del servidor y actualización de servicios. | `cav-frontend` |
| [CAV Backend](https://github.com/2402015-crypto/cav-backend/blob/main/README.md) | Configuración, autenticación, MySQL, TLS, compilación y servicios Windows. | `cav-backend`, archivo `README.md` |
| [CAV OCR Service](https://github.com/2402015-crypto/cav-backend/blob/main/ocr-service/README.md) | FastAPI, FastALPR, ONNX Runtime, ejecución y diagnóstico. | `cav-backend`, archivo `ocr-service/README.md` |
| Inventario de configuración | Perfiles, propiedades, secretos, dependencias de inicio y versiones. | `cav-frontend/.github/modernize/assessment/engines/facts/configuration-inventory.md` |

## Referencias de implementación mantenidas

- `cav-frontend/src/services/api/README.md`: límites y responsabilidades de los módulos de acceso a API.
- `cav-backend/backend-cav/src/main/resources/db/migration/README.md`: estado y alcance de las migraciones SQL.
- `cav-frontend/deploy/windows/`: scripts versionados de instalación, operación y validación de servicios.
- `cav-backend/cav.sql`: script SQL de inicialización del esquema.
- `cav-frontend/deploy/windows/.env.production.example` y `cav-frontend/deploy/windows/cav-app-user.sql.example`: plantillas sin credenciales reales.

## Criterio de mantenimiento

Los valores operativos se documentan a partir de los manifiestos, propiedades, plantillas y scripts versionados. Las contraseñas, claves privadas, archivos de entorno reales, datos personales y valores secretos no se copian a la documentación. Los artefactos generados y la configuración local quedan fuera de este índice.
