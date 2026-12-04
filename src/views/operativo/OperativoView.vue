<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import AccountDrawer from '@/components/operativo/AccountDrawer.vue'
import AboutModal from '@/components/operativo/AboutModal.vue'
import ConfirmModal from '@/components/admin/ConfirmModal.vue'
import logo from '@/images/Chable_Maroma-01.png'
import avatar from '@/images/Avatar.png'
import { getDailyStats } from '@/services/api/entradas'

const authStore = useAuthStore()
const router = useRouter()
const shell = ref(null)
const accountOpen = ref(false)
const aboutOpen = ref(false)
const logoutConfirmationOpen = ref(false)
const signingOut = ref(false)
const dailyStats = ref({ registros: 0, entradas: 0, salidas: 0 })
let dailyStatsTimer = null
const visualViewport = window.visualViewport

function syncMobileViewport() {
  if (!shell.value) return
  if (window.matchMedia('(max-width: 600px)').matches) {
    const height = visualViewport?.height || window.innerHeight
    document.documentElement.classList.add('operative-mobile-scroll-lock')
    document.documentElement.style.setProperty('--operative-viewport-height', `${height}px`)
    const focused = document.activeElement
    if (focused instanceof HTMLElement && shell.value.contains(focused)
      && focused.matches('input, textarea, select')) {
      window.requestAnimationFrame(() => focused.scrollIntoView({ block: 'nearest', behavior: 'auto' }))
    }
  } else {
    document.documentElement.classList.remove('operative-mobile-scroll-lock')
    document.documentElement.style.removeProperty('--operative-viewport-height')
  }
}

function openAccount() {
  accountOpen.value = true
  refreshDailyStats()
  dailyStatsTimer = window.setInterval(refreshDailyStats, 30000)
}

function closeAccount() {
  accountOpen.value = false
  window.clearInterval(dailyStatsTimer)
  dailyStatsTimer = null
}

async function refreshDailyStats() {
  try {
    const response = await getDailyStats()
    dailyStats.value = response.data.data || dailyStats.value
  } catch {
    // El drawer conserva el último conteo disponible si el backend no responde.
  }
}

async function goToHistory() {
  closeAccount()
  await router.push({ name: 'operativo-historial' })
}

async function logout() {
  signingOut.value = true
  try {
    await authStore.logout()
    await router.push('/login')
  } finally {
    signingOut.value = false
    closeAccount()
  }
}

function openAbout() {
  closeAccount()
  aboutOpen.value = true
}

function closeAbout() {
  aboutOpen.value = false
}

function requestLogout() {
  closeAccount()
  logoutConfirmationOpen.value = true
}

function cancelLogout() {
  logoutConfirmationOpen.value = false
}

async function confirmLogout() {
  logoutConfirmationOpen.value = false
  await logout()
}

onMounted(() => {
  syncMobileViewport()
  window.addEventListener('resize', syncMobileViewport)
  visualViewport?.addEventListener('resize', syncMobileViewport)
})

onBeforeUnmount(() => {
  window.clearInterval(dailyStatsTimer)
  window.removeEventListener('resize', syncMobileViewport)
  visualViewport?.removeEventListener('resize', syncMobileViewport)
  document.documentElement.classList.remove('operative-mobile-scroll-lock')
  document.documentElement.style.removeProperty('--operative-viewport-height')
})
</script>

<template>
  <div ref="shell" class="operative-shell">
    <header class="operative-header">
      <img class="operative-logo" :src="logo" alt="Chablé Maroma" />
      <button class="operative-profile" type="button" aria-label="Abrir menú de cuenta" @click="openAccount">
        <img :src="avatar" alt="" />
      </button>
    </header>

    <main class="operative-main">
      <RouterView />
    </main>

    <nav class="operative-nav" aria-label="Navegación operativa">
      <RouterLink class="operative-nav__item" active-class="operative-nav__item--active" :to="{ name: 'operativo-panel' }">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="m3.5 10.5 8.5-7 8.5 7v9a1 1 0 0 1-1 1h-5v-5h-5v5h-5a1 1 0 0 1-1-1v-9Z" /></svg>
        <span>Panel</span>
      </RouterLink>
      <RouterLink class="operative-nav__item" active-class="operative-nav__item--active" :to="{ name: 'operativo-entrada', query: { method: 'automatic' } }">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M13 5h5a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1h-5M4 12h10M10 8l4 4-4 4" /></svg>
        <span>Entrada</span>
      </RouterLink>
      <RouterLink class="operative-nav__item" active-class="operative-nav__item--active" :to="{ name: 'operativo-salida' }">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M11 5H6a1 1 0 0 0-1 1v12a1 1 0 0 0 1 1h5M20 12H10M16 8l4 4-4 4" /></svg>
        <span>Salida</span>
      </RouterLink>
      <RouterLink class="operative-nav__item" active-class="operative-nav__item--active" :to="{ name: 'operativo-activos' }">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 16V6a2 2 0 0 1 2-2h10l5 5v7M3 16h18M6 18.5a2 2 0 1 0 4 0M16 18.5a2 2 0 1 0 4 0" /></svg>
        <span>Activos</span>
      </RouterLink>
      <RouterLink class="operative-nav__item" active-class="operative-nav__item--active" :to="{ name: 'operativo-historial' }">
        <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.5" cy="10.5" r="6.5" /><path d="m16 16 5 5" /></svg>
        <span>Buscar</span>
      </RouterLink>
    </nav>

    <AccountDrawer
      :open="accountOpen"
      :user="authStore.user"
      :signing-out="signingOut"
      :daily-stats="dailyStats"
      @close="closeAccount"
      @history="goToHistory"
      @about="openAbout"
      @logout-request="requestLogout"
      @stats-refresh="refreshDailyStats"
    />

    <AboutModal :open="aboutOpen" @close="closeAbout" />
    <ConfirmModal
      :open="logoutConfirmationOpen"
      variant="operative"
      title="¿Desea cerrar sesión?"
      message="Se cerrará su sesión actual"
      confirm-label="Cerrar Sesión"
      @cancel="cancelLogout"
      @confirm="confirmLogout"
    />
  </div>
</template>