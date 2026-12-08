# PWA CAV

## Alcance

La PWA distribuye la interfaz CAV instalable desde el origen HTTPS de Spring Boot. El frontend no implementa persistencia de operaciones sin conexión: las funciones operativas requieren el backend disponible.

## Arquitectura

```mermaid
flowchart LR
    Browser["Chrome / Edge / Safari"]
    Manifest["manifest.webmanifest"]
    SW["Service worker generado"]
    Assets["Workbox precache: archivos estáticos"]
    App["Vue 3 + Vue Router"]
    API["Spring Boot /api"]

    Browser --> Manifest
    Browser --> SW
    SW --> Assets
    Browser --> App
    App -->|HTTPS, mismas rutas| API
    SW -. "No almacena ni intercepta respuestas de API" .-> API
```

`vite-plugin-pwa` genera `manifest.webmanifest` y `sw.js` durante el build. El helper `virtual:pwa-register` registra el service worker desde `src/App.vue`. El backend entrega el frontend y la API desde el mismo origen; el backend también incluye rutas SPA para `/operativo/**` y `/admin/**`.

## Manifest

La fuente única del manifest es la propiedad `manifest` en `vite.config.js`. Sus campos incluyen `name`, `short_name`, `description`, `start_url`, `scope`, `display: standalone`, `orientation: portrait`, `lang: es-MX`, colores, iconos, capturas, categorías y atajos.

| Campo | Valor |
|---|---|
| `start_url` | `/` |
| `scope` | `/` |
| `display` | `standalone` |
| `orientation` | `portrait` |
| `theme_color` | `#ffffff` |
| `background_color` | `#f4f7f9` |

El archivo de `dist/manifest.webmanifest` es generado y no debe editarse manualmente. El HTML declara también el idioma `es-MX`, el título de la aplicación, el icono Apple y los metadatos de mosaico Windows.

## Capturas y categorías

El manifest referencia capturas de la interfaz real para la ficha de instalación enriquecida:

| Captura | Dimensiones | Form factor | Contenido |
|---|---:|---|---|
| `public/assets/pwa/screenshots/cav-dashboard-wide.png` | 1440 × 810 | `wide` | Dashboard administrativo. |
| `public/assets/pwa/screenshots/cav-login-mobile.png` | 390 × 844 | `narrow` | Inicio de sesión en viewport móvil. |

Las imágenes se capturaron desde la aplicación compilada. El dashboard usa datos sintéticos y una identidad de prueba; no contiene credenciales ni datos operativos reales. `categories` declara `business` y `productivity`. Las capturas habilitan la presentación enriquecida cuando el navegador la soporta; su ausencia no sustituye los requisitos de instalación ni explica por sí sola el estado del certificado TLS.

## Iconos

Los PNG publicados se copian desde los recursos generados bajo `src/images`; la aplicación consume las copias de `public/assets/pwa/`.

| Recurso publicado | Fuente | Uso |
|---|---|---|
| `cav-icon-192.png` | `src/images/android/launchericon-192x192.png` | Icono PWA `any` de 192 × 192 y atajos. |
| `cav-icon-512.png` | `src/images/android/launchericon-512x512.png` | Icono PWA `any` de 512 × 512. |
| `cav-icon-maskable-512.png` | Variante derivada del icono Android 512 × 512 | `purpose: maskable`; fondo opaco y símbolo reducido dentro del área segura. |
| `apple-touch-icon.png` | `src/images/ios/180.png` | Icono Apple de 180 × 180, enlazado desde `index.html`. |
| `windows-tile-150.png` | `src/images/windows/Square150x150Logo.scale-100.png` | Imagen de mosaico heredado mediante `msapplication-TileImage`. |

El favicon existente se conserva. Los demás tamaños iOS y las escalas Windows permanecen como fuentes; no se publican si la integración no los necesita. Los iconos de shortcuts reutilizan el icono CAV de 192 × 192.

Los iconos actuales presentan un símbolo circular monocromo. La aceptación visual del diseño debe confirmarse con el equipo responsable de marca en los dispositivos de destino.

## Service worker y actualización

- `vite-plugin-pwa` utiliza `registerType: 'autoUpdate'`; Workbox descarga e instala el nuevo worker automáticamente.
- Al activarse una actualización, `onNeedReload` muestra un aviso en la interfaz. El usuario pulsa **Recargar** cuando sea seguro interrumpir la sesión actual.
- Workbox precachea el HTML de entrada, JavaScript, CSS, imágenes, iconos, fuentes y manifest publicados por el build.
- `navigateFallback` está deshabilitado. Las rutas de aplicación no se sirven desde el shell precacheado cuando el navegador está desconectado.
- No existe `runtimeCaching`, estrategia de caché para API, background sync ni cola de solicitudes.
- No editar `dist/sw.js`, `dist/workbox-*.js` o los archivos generados; ejecutar el build para regenerarlos.

## Caché y modo sin conexión

La caché de Workbox se limita a recursos estáticos enumerados por el patrón `globPatterns`. Las peticiones `/api`, respuestas autenticadas, JWT, credenciales y datos operativos no se agregan a la caché ni a una cola offline.

Si la conexión cae mientras la interfaz está abierta, se muestra un aviso. Las funciones que requieren el backend dejan de estar disponibles; CAV no guarda operaciones para sincronizarlas después. Si se intenta abrir o recargar la aplicación sin conexión, no se proporciona un fallback de navegación de la aplicación.

El navegador conserva el JWT mediante el mecanismo ya existente: `localStorage`, con lectura de compatibilidad desde `sessionStorage`. El service worker no accede a ese almacenamiento. La contraseña no se persiste; el login puede conservar el nombre de usuario cuando se solicita.

## Instalación

La instalación exige HTTPS con certificado confiable en el host productivo. `localhost` constituye una excepción para desarrollo. Las rutas públicas `/assets/**`, `/manifest.webmanifest`, `/sw.js` y `/workbox-*.js` están permitidas por la configuración actual del backend.

### Chrome Android y tablets Android

1. Abrir la URL HTTPS publicada en Chrome.
2. Esperar a que el manifest y el service worker terminen de cargar.
3. Seleccionar **Instalar aplicación** o **Añadir a pantalla de inicio**, según la versión del navegador.
4. Confirmar que el nombre y el icono de CAV aparecen correctamente.

### Samsung Internet

Abrir la URL HTTPS y utilizar la opción disponible en el menú **Añadir página a** o **Añadir a pantalla de inicio**. La etiqueta y disponibilidad de la opción dependen de la versión de Samsung Internet y del dispositivo.

### Edge en Windows 11

1. Abrir la URL HTTPS en Microsoft Edge.
2. Abrir **Configuración y más > Aplicaciones > Instalar este sitio como una aplicación**.
3. Confirmar el nombre y el icono y, si aplica, habilitar el acceso desde Inicio o la barra de tareas.

### iOS y iPadOS

En Safari, abrir la URL HTTPS, seleccionar **Compartir > Añadir a pantalla de inicio** y revisar el icono de 180 × 180. La instalación y las capacidades disponibles dependen de la versión del sistema operativo.

## Comprobación de instalación y límites

El build valida que el manifest, los iconos y el service worker se generen y puedan servirse en el entorno local. La validación de build no certifica que el diálogo de instalación aparezca en todos los navegadores.

No se ejecutaron instalaciones físicas en Chrome Android, Samsung Internet, tablets Android, Edge o Windows 11. La confirmación final requiere probar la URL productiva con HTTPS confiable en cada plataforma objetivo. iOS/iPadOS utiliza el flujo de Safari indicado arriba.

## Seguridad y autenticación

- El servicio HTTP de aplicación y los recursos estáticos se publican por HTTPS en producción.
- Las llamadas a `/api` siguen el cliente Axios, el bearer JWT, las rutas protegidas y los controles del backend existentes.
- No se modifican login, logout, expiración, roles ni almacenamiento del token.
- Workbox no cachea solicitudes ni respuestas de API.
- El JWT existente en `localStorage` es accesible para JavaScript del mismo origen; la mitigación de XSS sigue siendo necesaria. Esta implementación no cambia el modelo actual de autenticación.
- No se incluyen credenciales ni secretos en el manifest, los iconos o los archivos generados.

## Build y despliegue

Desde la raíz del repositorio frontend:

```powershell
npm ci
npm test
npm run build
.\build-cav.ps1
```

`npm run build` genera `dist/`. El build integrado incorpora los recursos PWA al JAR en `cav-backend/backend-cav/target/cav.jar`. La transferencia y actualización en Windows Server se describen en [docs/server-deployment.md](docs/server-deployment.md). Después de publicar el nuevo JAR, la actualización del service worker depende de que el navegador obtenga la versión publicada desde el mismo origen HTTPS.

## Diagnóstico

Si la instalación no aparece, comprobar en las herramientas de desarrollo del navegador:

1. `manifest.webmanifest` responde correctamente y enumera los iconos.
2. Cada URL de icono y captura responde `200` con tipo `image/png` y dimensiones declaradas.
3. `sw.js` se registra para el scope `/` y no muestra errores de instalación.
4. La aplicación se sirve desde un origen HTTPS con certificado confiable, vigente y con SAN que incluya el host utilizado.
5. El servidor entrega la versión nueva del JAR y no conserva una publicación anterior.

La revisión de producción del 8 de diciembre de 2026 detectó que `cav.hotel.local:8443` presenta un certificado autofirmado distinto de `Chable Root CA` y sin SAN. El diagnóstico completo y el estado de cadena están en [docs/pwa-production-diagnostic.md](docs/pwa-production-diagnostic.md). Mientras el servicio no presente una cadena confiable para el nombre DNS, el navegador puede marcar el origen como no seguro y bloquear la instalación o el service worker, aunque los recursos respondan correctamente.

El informe del estado previo a esta integración se conserva en [docs/pwa-audit.md](docs/pwa-audit.md).
