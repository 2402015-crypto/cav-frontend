<script setup>
import { nextTick, onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import SalidaCameraPanel from '@/components/operativo/salida/SalidaCameraPanel.vue'
import SalidaManualPanel from '@/components/operativo/salida/SalidaManualPanel.vue'
import SalidaSuccessView from '@/components/operativo/salida/SalidaSuccessView.vue'
import VehicleDetailsModal from '@/components/operativo/salida/VehicleDetailsModal.vue'

const route = useRoute()

const mode = ref('automatic')
const stage = ref('capture')
const record = ref(null)
const detailsOpen = ref(false)
const errorMessage = ref('')

function setMode(value) {
  mode.value = value
  stage.value = 'capture'
  record.value = null
  errorMessage.value = ''
}

function showRecord(value) {
  record.value = value
  detailsOpen.value = true
}

function reset() {
  record.value = null
  detailsOpen.value = false
  errorMessage.value = ''
  stage.value = 'capture'
  nextTick(() => window.scrollTo({ top: 0, left: 0, behavior: 'auto' }))
}

function completeRegistration(value) {
  record.value = value
  detailsOpen.value = false
  stage.value = 'success'
  nextTick(() => window.scrollTo({ top: 0, left: 0, behavior: 'auto' }))
}

function updateRecord(value) {
  record.value = { ...record.value, ...value }
}

function returnFromDetails() {
  detailsOpen.value = false
}

onMounted(() => {
  if (route.query.mode === 'manual') {
    mode.value = 'manual'
  }
})
</script>

<template>
  <section class="exit-page" :class="{ 'exit-page--capture': stage !== 'success' && mode === 'automatic' }">
    <header v-if="stage !== 'success'" class="exit-page__header">
      <div>
        <h1>Registrar Salida</h1>
        <p>Captura la placa para comenzar</p>
      </div>
      <button v-if="stage !== 'capture'" class="exit-page__back" type="button" @click="returnFromDetails">‹&nbsp; Volver</button>
    </header>

    <template v-if="stage !== 'success'">
      <div class="exit-mode-tabs">
        <button type="button" :class="{ 'exit-mode-tabs__active': mode === 'automatic' }"
          @click="setMode('automatic')">Capturar Placa</button>
        <button type="button" :class="{ 'exit-mode-tabs__active': mode === 'manual' }" @click="setMode('manual')">Buscar
          Visitante</button>
      </div>
      <SalidaCameraPanel v-if="mode === 'automatic'" :initial-record="record" @back="reset"
        @found="showRecord" @registered="completeRegistration" />
      <SalidaManualPanel v-else @found="showRecord"
        @registered="completeRegistration" />
    </template>
    <SalidaSuccessView v-else :record="record" @panel="reset" />
    <VehicleDetailsModal v-if="detailsOpen && record" :record="record"
      @close="returnFromDetails" @registered="completeRegistration"
      @observations-updated="updateRecord" />
  </section>
</template>