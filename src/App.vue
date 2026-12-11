<script setup>
import { nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { registerSW } from 'virtual:pwa-register'

const route = useRoute()
const pullToRefreshThreshold = 72
const pullDistance = ref(0)
const refreshing = ref(false)
const isOnline = ref(navigator.onLine)
const entryMotionActive = ref(false)
const updateNoticeVisible = ref(false)
let pullStart = null
let entryAnimationFrame = 0
let entryAnimationTimeout = 0
let updateNoticeTimeout = 0
let serviceWorkerRegistration = null
let serviceWorkerUpdateInterval = 0
const updateNoticeStorageKey = 'cav-pwa-updated-notice'

registerSW({
  immediate: true,
  onNeedReload() {
    handleServiceWorkerUpdate()
  },
  onRegisteredSW(_swUrl, registration) {
    serviceWorkerRegistration = registration || null
    if (serviceWorkerRegistration && !serviceWorkerUpdateInterval) {
      serviceWorkerUpdateInterval = window.setInterval(checkForServiceWorkerUpdate, 60_000)
    }
  },
  onRegisterError(error) {
    console.error('No se pudo registrar el service worker de CAV.', error)
  },
})

function checkForServiceWorkerUpdate() {
  if (!serviceWorkerRegistration || !navigator.onLine || document.visibilityState !== 'visible') return

  serviceWorkerRegistration.update().catch((error) => {
    console.error('No se pudo comprobar si hay una actualización de CAV.', error)
  })
}

function showUpdateNoticeAndReload() {
  if (document.visibilityState !== 'visible') return

  updateNoticeVisible.value = true
  if (updateNoticeTimeout) return

  updateNoticeTimeout = window.setTimeout(() => {
    updateNoticeTimeout = 0
    sessionStorage.removeItem(updateNoticeStorageKey)
    window.location.reload()
  }, 2_000)
}

function handleServiceWorkerUpdate() {
  sessionStorage.setItem(updateNoticeStorageKey, 'true')
  showUpdateNoticeAndReload()
}

function resumePendingServiceWorkerUpdate() {
  if (sessionStorage.getItem(updateNoticeStorageKey) === 'true') {
    showUpdateNoticeAndReload()
  }
}

function syncNetworkStatus() {
  isOnline.value = navigator.onLine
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
  if (document.visibilityState === 'visible') {
    playMobileEntryAnimation()
    resumePendingServiceWorkerUpdate()
    checkForServiceWorkerUpdate()
  } else if (updateNoticeTimeout) {
    window.clearTimeout(updateNoticeTimeout)
    updateNoticeTimeout = 0
  }
}

function handlePageShow() {
  playMobileEntryAnimation()
  resumePendingServiceWorkerUpdate()
  checkForServiceWorkerUpdate()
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
  resumePendingServiceWorkerUpdate()
  nextTick(resetInterfaceScroll)
  nextTick(playMobileEntryAnimation)
  window.addEventListener('focus', checkForServiceWorkerUpdate)
  window.addEventListener('online', syncNetworkStatus)
  window.addEventListener('offline', syncNetworkStatus)
  window.addEventListener('pageshow', handlePageShow)
  document.addEventListener('visibilitychange', handleAppVisibilityChange)
  document.addEventListener('touchstart', startPullToRefresh, { passive: true })
  document.addEventListener('touchmove', movePullToRefresh, { passive: false })
  document.addEventListener('touchend', finishPullToRefresh, { passive: true })
  document.addEventListener('touchcancel', cancelPullToRefresh, { passive: true })
})

onBeforeUnmount(() => {
  window.removeEventListener('focus', checkForServiceWorkerUpdate)
  window.removeEventListener('online', syncNetworkStatus)
  window.removeEventListener('offline', syncNetworkStatus)
  window.removeEventListener('pageshow', handlePageShow)
  document.removeEventListener('visibilitychange', handleAppVisibilityChange)
  document.removeEventListener('touchstart', startPullToRefresh)
  document.removeEventListener('touchmove', movePullToRefresh)
  document.removeEventListener('touchend', finishPullToRefresh)
  document.removeEventListener('touchcancel', cancelPullToRefresh)
  window.cancelAnimationFrame(entryAnimationFrame)
  window.clearTimeout(entryAnimationTimeout)
  window.clearTimeout(updateNoticeTimeout)
  window.clearInterval(serviceWorkerUpdateInterval)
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
  <div v-if="!isOnline || updateNoticeVisible" class="pwa-notices" aria-live="polite">
    <p v-if="!isOnline" class="pwa-notice pwa-notice--offline" role="status">
      Sin conexión. Las operaciones que requieren el servidor no están disponibles; no hay almacenamiento ni sincronización offline.
    </p>
    <p v-if="updateNoticeVisible" class="pwa-notice pwa-notice--update" role="status">
      Se actualizó a una nueva versión del sistema
    </p>
  </div>
  <div class="pwa-entry-surface" :class="{ 'pwa-entry-motion': entryMotionActive }">
    <RouterView />
  </div>
</template>

