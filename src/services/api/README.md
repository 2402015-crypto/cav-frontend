Los módulos de este directorio centralizan el acceso HTTP al backend. Las vistas y componentes consumen funciones de dominio; `http.js` mantiene la instancia Axios compartida, el token Bearer y el manejo de errores 401.

## Módulos actuales

| Archivo | Responsabilidad |
|---|---|
| `http.js` | Configura la URL base, timeout, encabezados, token de autorización y redirección ante sesión expirada. |
| `authService.js` y `auth.js` | Operaciones de inicio y cierre de sesión; `auth.js` conserva reexportaciones de compatibilidad. |
| `entradas.js` | Búsqueda y alta manual, captura OCR, estadísticas y sugerencias de catálogos usadas por entradas. |
| `salidas.js` | Búsqueda, detalle, registro y consulta de salidas e historial de accesos. |
| `catalogos.js` | Lectura, escritura y sugerencias de catálogos. |
| `users.js` | Operaciones de usuarios. |
| `auditoria.js` | Consulta y registro de exportaciones de auditoría. |
| `dashboardAdmin.js` | Datos del dashboard administrativo. |
| `status.js` | Estado de integración del backend. |

Las responsabilidades reflejan los módulos existentes. Un cambio de organización debe conservar las importaciones actuales o actualizar sus consumidores en la misma modificación.
