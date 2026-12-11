# Frontend CAV

## Alcance

El frontend ofrece las interfaces administrativa y operativa de CAV. En producción, sus recursos estáticos se empaquetan en el JAR del backend y comparten origen con la API.

## Tecnologías

| Área | Tecnología |
|---|---|
| Interfaz | Vue `^3.5.42`, Bootstrap `^5.3.8` |
| Navegación y estado | Vue Router `^5.3.1`, Pinia `^4.0.3` |
| Build | Vite `^8.2.2`, `@vitejs/plugin-vue` `^6.0.8` |
| HTTP | Axios `^1.12.2` |
| Gráficas y exportación | ApexCharts, fflate, jsPDF y jsPDF-AutoTable |
| PWA | `vite-plugin-pwa` `^1.3.0` y Workbox |
| Node.js | `^22.18.0 || >=24.12.0` |

Las versiones y scripts de npm se definen en `package.json`; `package-lock.json` fija el árbol de dependencias.

## Estructura

```text
src/
├── components/     Componentes administrativos y operativos
├── images/         Recursos gráficos de la aplicación y sus plataformas
├── router/         Rutas y control de navegación
├── services/api/   Clientes por dominio y configuración HTTP común
├── stores/         Estado Pinia de autenticación y catálogos
├── styles/         Estilos globales y de cada área
├── utils/          Utilidades y exportación de reportes
└── views/          Vistas administrativas, operativas y públicas
public/assets/pwa/  Recursos publicados para la PWA
```

## Configuración

Las variables con prefijo `VITE_` se incorporan a los recursos del cliente. No se utilizan para almacenar secretos.

| Variable | Función | Valor predeterminado |
|---|---|---|
| `VITE_API_URL` | URL base de Axios. | `/api` |
| `VITE_API_TIMEOUT` | Timeout HTTP en milisegundos. | `10000`; las solicitudes OCR usan un mínimo de `35000`. |
| `VITE_DEV_API_TARGET` | Destino del proxy `/api` de Vite. | `http://localhost:8080` |
| `CAV_DEV_HTTPS` | Control del HTTPS local de Vite. | `true` lo habilita; `false` lo deshabilita; sin valor se habilita si existen ambos certificados bajo `.certs/`. |

`.env.example` contiene los valores de desarrollo. `.env.production.example` configura la URL de API del build productivo. La configuración de ejecución del backend se administra en su propio repositorio.

## Desarrollo, pruebas y build

Instala dependencias y ejecuta el servidor de desarrollo:

```powershell
npm ci
npm run dev
```

Vite sirve por defecto en el puerto `5173` y enruta `/api` al destino indicado por `VITE_DEV_API_TARGET`. El HTTPS local utiliza `.certs/cav-key.pem` y `.certs/cav.pem` cuando está habilitado. `npm run preview` sirve localmente el build generado.

Las pruebas usan el ejecutor integrado de Node.js:

```powershell
npm test
```

Genera los recursos web y PWA en `dist/`:

```powershell
npm run build
```

El script `.\build-cav.ps1`, ejecutado desde la raíz de este repositorio, integra el build del frontend con `mvnw clean verify` del backend hermano. Requiere JDK 21 y genera `cav-backend/backend-cav/target/cav.jar`.

## Comunicación con la API

Los módulos de `src/services/api/` agrupan las llamadas HTTP por dominio y comparten la instancia Axios de `http.js`. En desarrollo, Vite enruta `/api` al backend local; en producción, la interfaz y la API se sirven desde el mismo origen. Las rutas y permisos de servidor pertenecen al backend.

## PWA

El manifest y el service worker se generan durante el build. Workbox precachea recursos estáticos, mientras que las solicitudes de API requieren conexión y no se guardan para sincronización posterior. La configuración de instalación, caché y actualización está descrita en [README-PWA.md](../../README-PWA.md).

## Consideraciones

- Los valores `VITE_*` son visibles en el bundle y no deben contener credenciales.
- La validación de roles en el cliente controla la navegación; la autorización efectiva corresponde al backend.
- La cámara requiere un contexto seguro, como HTTPS con certificado confiable o `localhost`.
