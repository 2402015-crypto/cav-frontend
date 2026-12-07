# CAV Frontend

## Descripción

Interfaz web progresiva de CAV para las tareas operativas y administrativas. En producción, Vite genera los recursos estáticos que Spring Boot incorpora y sirve desde el mismo origen que la API.

## Arquitectura

Vue 3 presenta las vistas y componentes; Vue Router gestiona las rutas y Pinia mantiene el estado de autenticación y catálogos. Los módulos de `src/services/api` comparten una instancia Axios, que adjunta el token Bearer y procesa respuestas de autenticación expirada.

```mermaid
flowchart LR
    Router["Vue Router"] --> Views["Vistas"]
    Views --> Components["Componentes"]
    Components --> Stores["Pinia"]
    Views --> ApiServices["Servicios de API"]
    Stores --> ApiServices
    ApiServices --> Http["Axios compartido"]
    Http --> Backend["Spring Boot /api"]
```

## Tecnologías

- Vue `^3.5.42`, Vue Router `^5.3.1` y Pinia `^4.0.3`.
- Vite `^8.2.2` y `@vitejs/plugin-vue` `^6.0.8`.
- Axios `^1.12.2`, Bootstrap `^5.3.8`.
- PWA mediante `vite-plugin-pwa` `^1.3.0` y Workbox; usa iconos generados por plataforma, caché de recursos estáticos y actualización confirmada por el usuario.
- Node.js según el rango `^22.18.0 || >=24.12.0` declarado en `package.json`.

## Estructura del proyecto

```text
cav-frontend/
├── public/
├── src/
│   ├── components/
│   ├── images/
│   ├── router/
│   ├── services/api/
│   ├── stores/
│   ├── styles/
│   ├── utils/
│   └── views/
├── deploy/windows/
├── build-cav.ps1
├── package.json
├── package-lock.json
└── vite.config.js
```

## Variables de entorno

Vite incorpora al bundle las variables con prefijo `VITE_`; no contienen secretos.

| Variable | Uso | Valor configurado |
|---|---|---|
| `VITE_API_URL` | URL base de API en el cliente HTTP. | Vacía en `.env.example`; el cliente usa `/api`. En producción la plantilla usa `/api`. |
| `VITE_API_TIMEOUT` | Timeout HTTP en milisegundos. | `10000`; las solicitudes OCR aplican un mínimo de `35000` ms. |
| `VITE_DEV_API_TARGET` | Destino del proxy Vite para `/api`. | `http://localhost:8080`. |
| `CAV_DEV_HTTPS` | Controla HTTPS del servidor Vite local. | Opcional: `true` lo habilita y `false` lo desactiva; con valor omitido depende de la presencia de `.certs/cav-key.pem` y `.certs/cav.pem`. |
| `BASE_URL` | Base de rutas de Vite/Vue Router. | La predeterminada de Vite; no se declara en las plantillas. |

## Compilación

Instala dependencias reproducibles y compila el frontend:

```powershell
npm ci
npm run build
```

El resultado se genera en `dist/`. La compilación integrada que añade esos archivos al JAR se ejecuta desde la raíz de este repositorio:

```powershell
.\build-cav.ps1
```

Ese script requiere npm y JDK 21, ejecuta `npm ci`, `npm run build` y `mvnw clean verify`. El artefacto se genera en `..\cav-backend\backend-cav\target\cav.jar`.

## Ejecución local

1. Instala Node.js dentro del rango de `package.json`.
2. Desde la raíz de `cav-frontend`, instala dependencias con `npm ci`.
3. Configura `.env` a partir de `.env.example` cuando el proxy necesite un destino distinto.
4. Inicia el backend en modo desarrollo en `http://localhost:8080`.
5. Inicia Vite:

```powershell
npm run dev
```

Vite sirve en el puerto `5173` y enruta `/api` al destino de `VITE_DEV_API_TARGET`. HTTPS local requiere los dos archivos de certificado indicados por `vite.config.js`. `npm run preview` sirve el build estático para revisión local.

## Build de producción

En producción no se ejecuta Vite como servicio: `build-cav.ps1` incluye `dist/` en el JAR ejecutable. El servidor de producción no requiere Node.js ni Maven. La configuración de compilación publicada se encuentra en este repositorio; la configuración de ejecución pertenece al backend.

## Aplicación PWA

El manifest y el service worker se generan con `vite-plugin-pwa` durante el build. Los iconos de despliegue están en `public/assets/pwa/`; sus fuentes por plataforma se conservan en `src/images/android`, `src/images/ios` y `src/images/windows`. Workbox precachea recursos estáticos, no almacena respuestas `/api` y no ofrece fallback de navegación offline.

El registro del service worker está en el arranque de Vue. Las actualizaciones se descargan automáticamente y la interfaz anuncia cuando el nuevo worker está listo; la recarga queda a cargo del usuario. La interfaz muestra el estado de conexión, pero no admite operaciones, almacenamiento ni sincronización offline. La guía operativa está en [README-PWA.md](../../README-PWA.md).

## Integración con backend

El cliente Axios usa `VITE_API_URL` o `/api`, establece `Accept: application/json` y adjunta `Authorization: Bearer <token>` desde el almacenamiento del navegador. La configuración de Vite dirige `/api` al backend local de desarrollo. En producción, los archivos Vue y la API comparten origen.

Los servicios de API están agrupados por dominio en `src/services/api/`. La configuración de autenticación y autorización de servidor está documentada en el README del backend dentro del repositorio `cav-backend`.

## Seguridad

- No incluir secretos ni credenciales en variables `VITE_*`; forman parte del bundle público.
- El token y los datos de sesión se guardan en `localStorage`; el interceptor elimina datos de sesión y redirige al login ante HTTP 401.
- Los permisos por rol se validan en backend; las restricciones de ruta del cliente son una capa de navegación, no una frontera de seguridad.
- En producción, frontend y API deben servirse por HTTPS confiable.
- No habilitar CORS con comodín. El despliegue integrado usa el mismo origen.
- Los certificados y llaves locales `.certs/` no se versionan.

## Solución de problemas

| Síntoma | Verificación |
|---|---|
| Error de red al consultar `/api` | Confirmar que el backend está activo en `8080`, MySQL escucha en `3307` y `VITE_DEV_API_TARGET` apunta al destino correcto. |
| Vite no inicia HTTPS | Verificar que `CAV_DEV_HTTPS` no esté forzando HTTPS sin ambos archivos bajo `.certs/`. |
| Cámara no disponible desde una tableta | Usar HTTPS con certificado confiable para el host; HTTP remoto no cumple el contexto seguro requerido por el navegador. |
| El gesto de arrastrar hacia abajo no actualiza la pantalla | En el área desplazable de la aplicación, iniciar el gesto desde el inicio del contenido y arrastrar hasta que aparezca «Suelta para actualizar». La aplicación recarga la vista actual al soltar. |
| No aparece la opción de instalar la PWA | Confirmar HTTPS confiable, manifest servido con sus iconos y service worker activo en el origen publicado; borrar datos del sitio únicamente después de verificar la versión desplegada. |
| La PWA muestra una actualización disponible | Finalizar las operaciones actuales y pulsar «Recargar»; si se pospone, la nueva versión se aplicará cuando se vuelva a cargar la aplicación. |
| La aplicación pierde conexión | El aviso de desconexión indica que las operaciones que necesitan el backend no están disponibles; no existe cola ni sincronización al reconectar. |
| La sesión vuelve al login | Revisar respuesta 401, expiración del JWT y estado de la cuenta en el backend. |
| OCR supera el timeout del cliente | El cliente limita OCR a un mínimo de 35 s; revisar disponibilidad y tiempos del servicio OCR y del backend. |

## Versionado

El paquete privado declara actualmente la versión `0.0.0`. El control de cambios se realiza con Git; los manifiestos no definen una estrategia de releases o numeración adicional.
