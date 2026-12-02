import { createRouter, createWebHistory } from 'vue-router'
import { useAuthStore } from '@/stores/auth'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  scrollBehavior() {
    return { left: 0, top: 0 }
  },
  routes: [
    {
      path: '/',
      redirect: '/login',
    },
    {
      path: '/login',
      component: () => import('@/views/LoginView.vue'),
      meta: { public: true, title: 'Iniciar sesión' },
    },
    {
      path: '/operativo',
      component: () => import('@/views/operativo/OperativoView.vue'),
      meta: { requiresAuth: true, roles: ['OPERATIVO', 'ADMIN'], title: 'Área operativa' },
      redirect: { name: 'operativo-panel' },
      children: [
        { path: 'panel', name: 'operativo-panel', component: () => import('@/views/operativo/OperativoSectionView.vue'), meta: { title: 'Panel operativo', sectionTitle: 'Panel Operativo' } },
        { path: 'entrada', name: 'operativo-entrada', component: () => import('@/views/operativo/EntradaView.vue'), meta: { title: 'Registrar entrada', sectionTitle: 'Registrar Entrada' } },
        { path: 'salida', name: 'operativo-salida', component: () => import('@/views/operativo/SalidaView.vue'), meta: { title: 'Registrar salida', sectionTitle: 'Registrar Salida' } },
        { path: 'activos', name: 'operativo-activos', component: () => import('@/views/operativo/ActivosView.vue'), meta: { title: 'Vehículos activos', sectionTitle: 'Vehículos Activos' } },
        { path: 'buscar', name: 'operativo-buscar', component: () => import('@/views/operativo/HistorialAccesosView.vue'), meta: { title: 'Buscar', sectionTitle: 'Buscar' } },
        { path: 'historial', name: 'operativo-historial', component: () => import('@/views/operativo/HistorialAccesosView.vue'), meta: { title: 'Historial de accesos', sectionTitle: 'Historial de accesos' } },
      ],
    },
    {
      path: '/admin',
      component: () => import('@/views/admin/AdminView.vue'),
      meta: { requiresAuth: true, roles: ['ADMIN'], title: 'Administración' },
      redirect: { name: 'admin-dashboard' },
      children: [
        { path: 'dashboard', name: 'admin-dashboard', component: () => import('@/views/admin/DashboardAdminView.vue'), meta: { title: 'Dashboard administrativo', sectionTitle: 'Dashboard Administrativo' } },
        { path: 'vehiculos-activos', name: 'admin-vehiculos-activos', component: () => import('@/views/admin/VehiculosActivosAdminView.vue'), meta: { title: 'Vehículos activos', sectionTitle: 'Vehículos activos' } },
        { path: 'visitas-empresas', name: 'admin-visitas-empresas', component: () => import('@/views/admin/VisitasEmpresasAdminView.vue'), meta: { title: 'Visitas de empresas y compañías', sectionTitle: 'Visitas de empresas y compañías' } },
        { path: 'usuarios', name: 'admin-usuarios', component: () => import('@/views/admin/UsersView.vue'), meta: { title: 'Usuarios', sectionTitle: 'Usuarios' } },
        { path: 'bitacora', name: 'admin-bitacora', component: () => import('@/views/admin/BitacoraView.vue'), meta: { title: 'Bitácora', sectionTitle: 'Bitácora' } },
        { path: 'historial', name: 'admin-historial', component: () => import('@/views/admin/HistorialRegistrosView.vue'), meta: { title: 'Historial de registros', sectionTitle: 'Historial de registros' } },
        { path: 'historial/hoy', name: 'admin-historial-hoy', component: () => import('@/views/admin/HistorialRegistrosView.vue'), meta: { title: 'Registros de accesos del día', sectionTitle: 'Registros de accesos del día', todayOnly: true } },
        { path: 'historial/vehiculo/:id', name: 'admin-vehiculo-detalle', component: () => import('@/views/admin/VehiculoDetalleView.vue'), meta: { title: 'Detalle del vehículo', sectionTitle: 'Detalle del vehículo' } },
        { path: 'configuracion', name: 'admin-configuracion', component: () => import('@/views/admin/CatalogosView.vue'), meta: { title: 'Catálogos', sectionTitle: 'Catálogos' } },
      ],
    },
    {
      path: '/unauthorized',
      component: () => import('@/views/UnauthorizedView.vue'),
      meta: { public: true, title: 'Acceso denegado' },
    },
    {
      path: '/:pathMatch(.*)*',
      component: () => import('@/views/PlaceholderView.vue'),
      meta: { title: 'Página no encontrada' },
    },
  ],
})

router.beforeEach((to) => {
  const authStore = useAuthStore()
  document.title = to.meta.title || 'CAV'

  if (to.meta.requiresAuth && !authStore.isAuthenticated) {
    return { path: '/login', query: { redirect: to.fullPath } }
  }

  if (to.meta.roles?.length && !to.meta.roles.includes(authStore.user?.rol)) {
    return authStore.isAuthenticated ? '/unauthorized' : '/login'
  }

  if (to.path === '/login' && authStore.isAuthenticated) {
    return authStore.user?.rol === 'ADMIN' ? '/admin' : '/operativo'
  }
})

export default router
