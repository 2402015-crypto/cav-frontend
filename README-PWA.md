# PWA CAV

## Alcance

CAV puede instalarse como aplicación desde un origen HTTPS. La interfaz y las operaciones dependen del backend; la PWA no ofrece registro offline ni sincronización de operaciones.

## Manifest

La configuración fuente está en `vite.config.js`. `vite-plugin-pwa` genera `dist/manifest.webmanifest` durante el build.

| Propiedad | Valor |
|---|---|
| `id`, `start_url`, `scope` | `/` |
| `display` | `standalone` |
| `orientation` | `portrait` |
| `theme_color`, `background_color` | `#24211f` |
| `lang` | `es-MX` |
| `categories` | `business`, `productivity` |

El manifest incluye iconos `any` de 192 × 192 y 512 × 512, un icono `maskable` de 512 × 512, dos accesos directos y las capturas siguientes:

| Archivo fuente | URL publicada | Dimensiones | Formato |
|---|---|---:|---|
| `public/assets/pwa/screenshots/cav-dashboard-wide.png` | `/assets/pwa/screenshots/cav-dashboard-wide.png` | 1440 × 810 | `wide` |
| `public/assets/pwa/screenshots/cav-login-mobile.png` | `/assets/pwa/screenshots/cav-login-mobile.png` | 390 × 844 | Móvil |

Las imágenes ubicadas bajo `public/assets/pwa/` se copian al directorio `dist/assets/pwa/`. `index.html` referencia el favicon, el icono Apple y la imagen del mosaico Windows.

## Service worker

`src/App.vue` registra el service worker generado por Workbox. La configuración de `vite.config.js` activa `registerType: 'autoUpdate'`, `skipWaiting` y `clientsClaim`.

Workbox precachea recursos estáticos del build. No hay `runtimeCaching`, almacenamiento de respuestas `/api`, fallback de navegación offline ni cola de solicitudes. Las funciones que requieren el backend necesitan conexión.

Cuando un service worker nuevo se activa, la aplicación muestra durante dos segundos **Se actualizó a una nueva versión del sistema** y recarga para utilizar la versión nueva. Si la página está oculta, la notificación y la recarga esperan hasta que vuelva a estar visible. Mientras la aplicación está abierta, se comprueban actualizaciones cada minuto y al recuperar visibilidad o foco.

El estado de conexión se comunica en la interfaz. Perder conectividad no conserva operaciones para enviarlas posteriormente.

## Instalación

La instalación requiere servir la aplicación desde HTTPS con un certificado confiable. `localhost` es válido para desarrollo. En producción, el servidor publica desde el mismo origen el frontend, el manifest y los recursos de la PWA.

- **Chrome en Android:** abrir la aplicación y seleccionar **Instalar aplicación** o **Añadir a pantalla de inicio**, según la versión del navegador.
- **Chrome en escritorio:** usar la opción de instalación disponible en el menú del navegador o el indicador de instalación de la barra de direcciones.
- **Microsoft Edge en Windows:** abrir **Configuración y más > Aplicaciones > Instalar este sitio como una aplicación**.
- **Safari en iOS o iPadOS:** abrir **Compartir > Añadir a pantalla de inicio**.
- **Samsung Internet:** usar la opción de añadir la página a la pantalla de inicio, si está disponible en esa versión.

Los nombres y la disponibilidad de las opciones dependen del navegador y del sistema operativo.

## Build y comprobación

Desde la raíz del frontend:

```powershell
npm ci
npm test
npm run build
.\build-cav.ps1
```

`npm run build` genera `dist/`. El build integrado incorpora los recursos PWA al JAR en `cav-backend/backend-cav/target/cav.jar`. La transferencia y actualización en Windows se describen en [docs/server-deployment.md](docs/server-deployment.md). Después de publicar el nuevo JAR, la actualización del service worker depende de que el navegador obtenga la versión publicada desde el mismo origen HTTPS.

## Diagnóstico

Si la instalación no aparece, comprobar en las herramientas de desarrollo del navegador:

1. `manifest.webmanifest` responde correctamente y enumera los iconos.
2. Cada URL de icono y captura responde `200` con tipo `image/png` y dimensiones declaradas.
3. `sw.js` se registra para el scope `/` y no muestra errores de instalación.
4. La aplicación se sirve desde un origen HTTPS con certificado confiable, vigente y con SAN que incluya el host utilizado.
5. El servidor entrega la versión nueva del JAR y no conserva una publicación anterior.

