<script setup>
import { nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { registerSW } from 'virtual:pwa-register'

const route = useRoute()
const pullToRefreshThreshold = 72
const pullDistance = ref(0)
const refreshing = ref(false)
const isOnline = ref(navigator.onLine)
const updateAvailable = ref(false)
const entryMotionActive = ref(false)
let pullStart = null
let entryAnimationFrame = 0
let entryAnimationTimeout = 0

const reloadServiceWorker = registerSW({
  immediate: true,
  onNeedReload() {
    updateAvailable.value = true
  },
  onRegisterError(error) {
    console.error('No se pudo registrar el service worker de CAV.', error)
  },
})

function syncNetworkStatus() {
  isOnline.value = navigator.onLine
}

function applyPwaUpdate() {
  reloadServiceWorker(true)
}

function playMobileEntryAnimation() {
  const isStandalone = window.matchMedia('(display-mode: standalone)').matches
    || navigator.standalone === true
  const isMobile = window.matchMedia('(max-width: 768px)').matches
  if (!isStandalone || !isMobile) return

  window.clearTimeout(entryAnimationTimeout)
  window.cancelAnimationFrame(entryAnimationFrame)
  entryMotionActive.value = false
  entryAnimationFrame = window.requestAnimationFrame(() => {
    entryAnimationFrame = window.requestAnimationFrame(() => {
      entryAnimationFrame = 0
      entryMotionActive.value = true
      entryAnimationTimeout = window.setTimeout(() => {
        entryMotionActive.value = false
        entryAnimationTimeout = 0
      }, 520)
    })
  })
}

function handleAppVisibilityChange() {
  if (document.visibilityState === 'visible') playMobileEntryAnimation()
}

function resetInterfaceScroll() {
  window.scrollTo({ top: 0, left: 0, behavior: 'auto' })
  document.documentElement.scrollTop = 0
  document.body.scrollTop = 0
}

function getPullScrollContainer(target) {
  if (!(target instanceof Element)) return null

  const container = target.closest('.operative-main, .admin-main')
  if (!container || target.closest('input, textarea, select, [contenteditable="true"], [role="dialog"], [aria-modal="true"]')) {
    return null
  }

  for (let element = target; element && element !== container; element = element.parentElement) {
    const overflowY = window.getComputedStyle(element).overflowY
    const isScrollable = (overflowY === 'auto' || overflowY === 'scroll')
      && element.scrollHeight > element.clientHeight
    if (isScrollable) return null
  }

  if (container.scrollTop > 0) return null

  const containerOverflowY = window.getComputedStyle(container).overflowY
  const containerIsScrollable = (containerOverflowY === 'auto' || containerOverflowY === 'scroll')
    && container.scrollHeight > container.clientHeight
  const pageScrollTop = window.scrollY || document.documentElement.scrollTop || document.body.scrollTop
  if (!containerIsScrollable && pageScrollTop > 0) return null

  return container
}

function startPullToRefresh(event) {
  if (event.touches.length !== 1) {
    pullStart = null
    return
  }

  const container = getPullScrollContainer(event.target)
  if (!container) {
    pullStart = null
    return
  }

  pullStart = {
    x: event.touches[0].clientX,
    y: event.touches[0].clientY,
  }
}

function movePullToRefresh(event) {
  if (!pullStart || event.touches.length !== 1) {
    pullStart = null
    pullDistance.value = 0
    return
  }

  const touch = event.touches[0]
  const deltaX = touch.clientX - pullStart.x
  const deltaY = touch.clientY - pullStart.y
  if (deltaY <= 0 || Math.abs(deltaX) > deltaY) {
    pullStart = null
    pullDistance.value = 0
    return
  }

  if (deltaY < 5) return

  if (event.cancelable) event.preventDefault()
  pullDistance.value = Math.min(deltaY * 0.6, 96)
}

function finishPullToRefresh() {
  if (pullDistance.value >= pullToRefreshThreshold) {
    refreshing.value = true
    window.location.reload()
  } else {
    pullDistance.value = 0
  }
  pullStart = null
}

function cancelPullToRefresh() {
  pullStart = null
  pullDistance.value = 0
}

onMounted(() => {
  nextTick(resetInterfaceScroll)
  nextTick(playMobileEntryAnimation)
  window.addEventListener('online', syncNetworkStatus)
  window.addEventListener('offline', syncNetworkStatus)
  window.addEventListener('pageshow', playMobileEntryAnimation)
  document.addEventListener('visibilitychange', handleAppVisibilityChange)
  document.addEventListener('touchstart', startPullToRefresh, { passive: true })
  document.addEventListener('touchmove', movePullToRefresh, { passive: false })
  document.addEventListener('touchend', finishPullToRefresh, { passive: true })
  document.addEventListener('touchcancel', cancelPullToRefresh, { passive: true })
})

onBeforeUnmount(() => {
  window.removeEventListener('online', syncNetworkStatus)
  window.removeEventListener('offline', syncNetworkStatus)
  window.removeEventListener('pageshow', playMobileEntryAnimation)
  document.removeEventListener('visibilitychange', handleAppVisibilityChange)
  document.removeEventListener('touchstart', startPullToRefresh)
  document.removeEventListener('touchmove', movePullToRefresh)
  document.removeEventListener('touchend', finishPullToRefresh)
  document.removeEventListener('touchcancel', cancelPullToRefresh)
  window.cancelAnimationFrame(entryAnimationFrame)
  window.clearTimeout(entryAnimationTimeout)
})

watch(() => route.fullPath, () => {
  nextTick(resetInterfaceScroll)
})
</script>

<template>
  <div
    class="pull-refresh-indicator"
    :class="{
      'pull-refresh-indicator--visible': pullDistance > 0 || refreshing,
      'pull-refresh-indicator--ready': pullDistance >= pullToRefreshThreshold,
    }"
    role="status"
    aria-live="polite"
    :aria-hidden="pullDistance === 0 && !refreshing"
  >
    <span class="pull-refresh-indicator__spinner" aria-hidden="true"></span>
    {{ refreshing ? 'Actualizando…' : pullDistance >= pullToRefreshThreshold ? 'Suelta para actualizar' : 'Desliza para actualizar' }}
  </div>
  <div v-if="!isOnline || updateAvailable" class="pwa-notices" aria-live="polite">
    <p v-if="!isOnline" class="pwa-notice pwa-notice--offline" role="status">
      Sin conexión. Las operaciones que requieren el servidor no están disponibles; no hay almacenamiento ni sincronización offline.
    </p>
    <div v-if="updateAvailable" class="pwa-notice pwa-notice--update" role="status">
      <span>Hay una actualización disponible. Actualiza para cargar la nueva versión.</span>
      <button type="button" @click="applyPwaUpdate">Actualizar ahora</button>
    </div>
  </div>
  <div class="pwa-entry-surface" :class="{ 'pwa-entry-motion': entryMotionActive }">
    <RouterView />
  </div>
</template>

