<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import { createManualEntry, suggestBrands, suggestColors, suggestCompanies, suggestTransporters } from '@/services/api/entradas'
import { capitalizeFirstLetter } from '@/utils/text'

const props = defineProps({
  typeKey: { type: String, required: true },
  typeLabel: { type: String, required: true },
  plate: { type: String, required: true },
  initialData: { type: Object, default: null },
  ocrId: { type: Number, default: null },
  registrationMethod: { type: String, default: 'Manual' },
})

const emit = defineEmits(['back', 'registered'])
const isProvider = computed(() => props.typeKey === 'proveedores')
const isTransporter = computed(() => props.typeKey === 'transportadoras')
const isTaxi = computed(() => props.typeKey === 'taxis')
const now = new Date()
const fechaEntradaInicio = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}T${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}:${String(now.getSeconds()).padStart(2, '0')}`
const textFields = ['nombreCompleto', 'area', 'empresa', 'transportadora', 'marca', 'color', 'numeroUnidad', 'villa', 'observaciones']
const form = ref({
  nombreCompleto: capitalizeFirstLetter(props.initialData?.nombreCompleto || ''),
  area: isTaxi.value ? '' : capitalizeFirstLetter(props.initialData?.destino || props.initialData?.area || ''),
  empresa: capitalizeFirstLetter(props.initialData?.empresa || ''),
  transportadora: capitalizeFirstLetter(props.initialData?.transportadora || ''),
  marca: capitalizeFirstLetter(props.initialData?.marca || ''),
  placa: props.initialData?.placa || props.plate,
  color: capitalizeFirstLetter(props.initialData?.color || ''),
  numeroUnidad: capitalizeFirstLetter(props.initialData?.numeroUnidad || ''),
  villa: isTransporter.value || isTaxi.value ? '' : capitalizeFirstLetter(props.initialData?.villa || ''),
  tipoMovimiento: isTransporter.value ? '' : props.initialData?.tipoMovimiento || '',
  numeroPax: isTransporter.value ? null : props.initialData?.numeroPax ?? null,
  observaciones: '',
})
const fecha = `${String(now.getDate()).padStart(2, '0')}/${String(now.getMonth() + 1).padStart(2, '0')}/${now.getFullYear()}`
const hora = now.toLocaleTimeString('es-MX', { hour: '2-digit', minute: '2-digit' })
const brandSuggestions = ref([])
const colorSuggestions = ref([])
const companySuggestions = ref([])
const transporterSuggestions = ref([])
const activeSuggestion = ref('')
const saving = ref(false)
const errorMessage = ref('')
const composingFields = new Set()
let suggestionRequest = 0
let suggestionTimer

function normalizeTextFields() {
  for (const field of textFields) {
    if (composingFields.has(field)) continue
    const value = form.value[field]
    if (typeof value !== 'string') continue
    const normalized = capitalizeFirstLetter(value)
    if (value !== normalized) form.value[field] = normalized
  }
}

watch(form, normalizeTextFields, { deep: true, flush: 'sync' })

function startTextComposition(field) {
  composingFields.add(field)
}

function finishTextComposition(field, event) {
  composingFields.delete(field)
  const normalized = capitalizeFirstLetter(event.target.value)
  event.target.value = normalized
  form.value[field] = normalized
  return normalized
}

function sanitizePax(event) {
  const digitsOnly = event.target.value.replace(/\D/g, '')
  event.target.value = digitsOnly
  form.value.numeroPax = digitsOnly === '' ? null : Number(digitsOnly)
}

const valid = computed(() => form.value.nombreCompleto.trim() && form.value.placa.trim()
  && (isProvider.value ? form.value.empresa.trim()
    : isTransporter.value ? form.value.transportadora.trim() && form.value.tipoMovimiento
    : isTaxi.value ? true
    : form.value.marca.trim() && form.value.color.trim()))

async function suggest(kind, value) {
  activeSuggestion.value = kind
  const requestId = ++suggestionRequest
  window.clearTimeout(suggestionTimer)
  const query = capitalizeFirstLetter(value.trim())
  if (!query) {
    clearSuggestions(kind)
    return
  }
  clearSuggestions(kind)
  suggestionTimer = window.setTimeout(async () => {
    try {
      const response = kind === 'marca'
        ? await suggestBrands(query)
        : kind === 'color' ? await suggestColors(query)
          : kind === 'empresa' ? await suggestCompanies(query) : await suggestTransporters(query)
      if (requestId !== suggestionRequest) return
      setSuggestions(kind, response.data.data || [])
    } catch {
      if (requestId !== suggestionRequest) return
      clearSuggestions(kind)
    }
  }, 250)
}

function clearSuggestions(kind) {
  if (kind === 'marca') brandSuggestions.value = []
  else if (kind === 'color') colorSuggestions.value = []
  else if (kind === 'empresa') companySuggestions.value = []
  else transporterSuggestions.value = []
}

function setSuggestions(kind, suggestions) {
  if (kind === 'marca') brandSuggestions.value = suggestions
  else if (kind === 'color') colorSuggestions.value = suggestions
  else if (kind === 'empresa') companySuggestions.value = suggestions
  else transporterSuggestions.value = suggestions
}

function handleSuggestionInput(kind, event) {
  activeSuggestion.value = kind
  suggest(kind, event.target.value)
}

function handleSuggestionCompositionEnd(kind, event) {
  suggest(kind, finishTextComposition(kind, event))
}

function chooseSuggestion(kind, item, event) {
  const selectedValue = capitalizeFirstLetter(item.nombre)
  const input = event.currentTarget.closest('.entry-autocomplete')?.querySelector('input')
  const wasComposing = composingFields.has(kind)

  suggestionRequest++
  window.clearTimeout(suggestionTimer)
  composingFields.delete(kind)
  if (input) {
    input.value = selectedValue
    if (wasComposing) {
      // Termina la composición móvil para que Vue aplique el valor al input enfocado.
      input.dispatchEvent(new Event('compositionend', { bubbles: true }))
    }
  }
  form.value[kind] = selectedValue
  suggestionRequest++
  window.clearTimeout(suggestionTimer)
  activeSuggestion.value = ''
}

onBeforeUnmount(() => {
  suggestionRequest++
  window.clearTimeout(suggestionTimer)
})

async function submit() {
  if (!valid.value || saving.value) return
  normalizeTextFields()
  saving.value = true
  errorMessage.value = ''
  try {
    const response = await createManualEntry({
      tipoRegistro: props.typeKey,
      ...form.value,
      fechaEntrada: fechaEntradaInicio,
      transportadora: isTransporter.value ? form.value.transportadora : null,
      tipoMovimiento: isTransporter.value ? form.value.tipoMovimiento : null,
      villa: isTransporter.value || isTaxi.value ? form.value.villa : null,
      numeroPax: isTransporter.value ? form.value.numeroPax : null,
      numeroUnidad: isTaxi.value ? form.value.numeroUnidad : null,
      destino: isTaxi.value || isProvider.value ? form.value.area : null,
      idOcr: props.ocrId,
      metodoRegistro: props.registrationMethod,
      marca: form.value.marca.trim() || null,
      color: form.value.color.trim() || null,
    })
    emit('registered', response.data.data)
  } catch (error) {
    errorMessage.value = error.response?.data?.message || 'No fue posible registrar la entrada.'
  } finally {
    saving.value = false
  }
}
</script>

<template>
  <section class="entry-form-card">
    <div class="entry-form-type">
      <span class="entry-form-type__icon"><svg v-if="isTaxi" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 15h14l-1-6H6zM7 15l-1 3M17 15l1 3M8 9l2-3h4l2 3" /><circle cx="8" cy="18" r="1" /><circle cx="16" cy="18" r="1" /></svg><svg v-else-if="isTransporter" viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="4" width="16" height="14" rx="2" /><path d="M4 12h16M8 8h.1M16 8h.1M7 18v2M17 18v2" /><circle cx="8" cy="15" r="1" /><circle cx="16" cy="15" r="1" /></svg><svg v-else-if="isProvider" viewBox="0 0 24 24" aria-hidden="true"><path d="M3 6h11v10H3zM14 10h4l3 3v3h-7z" /><circle cx="7" cy="18" r="2" /><circle cx="18" cy="18" r="2" /></svg><svg v-else viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="8" r="3" /><path d="M5 20c.8-3.4 3-5 7-5s6.2 1.6 7 5" /></svg></span>
      <div><label>TIPO DE REGISTRO</label><strong>{{ typeKey === 'general' ? 'Colaborador' : typeLabel }}</strong></div>
    </div>
    <div class="entry-form-fields">
      <label>FECHA<input :value="fecha" type="text" readonly /></label>
      <label>HORA DE ENTRADA<input :value="hora" type="text" readonly /></label>
      <label>{{ isTaxi || isTransporter ? 'NOMBRE COMPLETO DEL CONDUCTOR' : 'NOMBRE COMPLETO' }}<input v-model="form.nombreCompleto" type="text" placeholder="Nombre completo" @compositionstart="startTextComposition('nombreCompleto')" @compositionend="finishTextComposition('nombreCompleto', $event)" /></label>
      <label v-if="isProvider" class="entry-autocomplete">NOMBRE DE LA EMPRESA<div class="entry-autocomplete__control"><input v-model="form.empresa" type="text" placeholder="Escribe para buscar o crear una empresa" @input="handleSuggestionInput('empresa', $event)" @compositionstart="startTextComposition('empresa')" @compositionend="handleSuggestionCompositionEnd('empresa', $event)" @focus="suggest('empresa', form.empresa)" /><span v-if="activeSuggestion === 'empresa' && companySuggestions.length" class="entry-suggestions"><button v-for="item in companySuggestions" :key="item.id" type="button" @pointerdown.prevent="chooseSuggestion('empresa', item, $event)" @click.prevent="chooseSuggestion('empresa', item, $event)">{{ capitalizeFirstLetter(item.nombre) }}</button></span></div><small class="entry-field-help">Si la empresa no existe, se guardará automáticamente para futuras sugerencias.</small></label>
      <label v-if="isTransporter" class="entry-autocomplete">COMPAÑÍA O AGENCIA<div class="entry-autocomplete__control"><input v-model="form.transportadora" type="text" placeholder="Nombre de la compañía" @input="handleSuggestionInput('transportadora', $event)" @compositionstart="startTextComposition('transportadora')" @compositionend="handleSuggestionCompositionEnd('transportadora', $event)" @focus="suggest('transportadora', form.transportadora)" /><span v-if="activeSuggestion === 'transportadora' && transporterSuggestions.length" class="entry-suggestions"><button v-for="item in transporterSuggestions" :key="item.id" type="button" @pointerdown.prevent="chooseSuggestion('transportadora', item, $event)" @click.prevent="chooseSuggestion('transportadora', item, $event)">{{ capitalizeFirstLetter(item.nombre) }}</button></span></div><small class="entry-field-help">Si la transportadora no existe, se guardará automáticamente para futuras sugerencias.</small></label>
      <label v-if="!isTransporter && !isTaxi">{{ isProvider ? 'ÁREA DE DESTINO' : 'ÁREA' }}<input v-model="form.area" type="text" :placeholder="isProvider ? 'Área de destino' : 'Nombre del área'" @compositionstart="startTextComposition('area')" @compositionend="finishTextComposition('area', $event)" /></label>
      <label class="entry-autocomplete">MARCA DEL VEHÍCULO<div class="entry-autocomplete__control"><input v-model="form.marca" type="text" :placeholder="isProvider || isTransporter || isTaxi ? 'N/A' : 'Marca'" @input="handleSuggestionInput('marca', $event)" @compositionstart="startTextComposition('marca')" @compositionend="handleSuggestionCompositionEnd('marca', $event)" @focus="suggest('marca', form.marca)" /><span v-if="activeSuggestion === 'marca' && brandSuggestions.length" class="entry-suggestions"><button v-for="item in brandSuggestions" :key="item.id" type="button" @pointerdown.prevent="chooseSuggestion('marca', item, $event)" @click.prevent="chooseSuggestion('marca', item, $event)">{{ capitalizeFirstLetter(item.nombre) }}</button></span></div></label>
      <label>PLACA VEHICULAR<input v-model="form.placa" type="text" readonly /></label>
      <label v-if="!isTransporter && !isTaxi" class="entry-autocomplete">COLOR<div class="entry-autocomplete__control"><input v-model="form.color" type="text" :placeholder="isProvider ? 'N/A' : 'Color'" @input="handleSuggestionInput('color', $event)" @compositionstart="startTextComposition('color')" @compositionend="handleSuggestionCompositionEnd('color', $event)" @focus="suggest('color', form.color)" /><span v-if="activeSuggestion === 'color' && colorSuggestions.length" class="entry-suggestions"><button v-for="item in colorSuggestions" :key="item.id" type="button" @pointerdown.prevent="chooseSuggestion('color', item, $event)" @click.prevent="chooseSuggestion('color', item, $event)">{{ capitalizeFirstLetter(item.nombre) }}</button></span></div></label>
      <label v-if="isTransporter">TIPO DE MOVIMIENTO
        <span class="entry-movement-options"><button type="button" :class="{ 'entry-movement-option--active': form.tipoMovimiento === 'IN' }" @click="form.tipoMovimiento = 'IN'">▣&nbsp; IN</button><button type="button" :class="{ 'entry-movement-option--active': form.tipoMovimiento === 'OUT' }" @click="form.tipoMovimiento = 'OUT'">□&nbsp; OUT</button></span>
      </label>
      <label v-if="isTransporter">VILLA<input v-model="form.villa" type="text" placeholder="Número de villa" @compositionstart="startTextComposition('villa')" @compositionend="finishTextComposition('villa', $event)" /></label>
      <label v-if="isTransporter">NÚMERO DE PASAJEROS (PAX)<input :value="form.numeroPax ?? ''" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="3" placeholder="Número de pasajeros" @input="sanitizePax($event)" /></label>
      <label v-if="isTaxi">NÚMERO DE UNIDAD<input v-model="form.numeroUnidad" type="text" placeholder="Unidad" @compositionstart="startTextComposition('numeroUnidad')" @compositionend="finishTextComposition('numeroUnidad', $event)" /></label>
      <label v-if="isTaxi">VILLA<input v-model="form.villa" type="text" placeholder="Número de villa" @compositionstart="startTextComposition('villa')" @compositionend="finishTextComposition('villa', $event)" /></label>
      <label v-if="isTaxi">DESTINO<input v-model="form.area" type="text" placeholder="Destino" @compositionstart="startTextComposition('area')" @compositionend="finishTextComposition('area', $event)" /></label>
      <label>OBSERVACIONES<textarea v-model="form.observaciones" placeholder="Notas adicionales" @compositionstart="startTextComposition('observaciones')" @compositionend="finishTextComposition('observaciones', $event)" /></label>
    </div>
    <p v-if="errorMessage" class="entry-form-error" role="alert">{{ errorMessage }}</p>
    <button class="entry-form-submit" type="button" :disabled="!valid || saving" @click="submit"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M13 5h5a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1h-5M4 12h10M10 8l4 4-4 4" /></svg>Registrar Entrada · {{ hora }}</button>
  </section>
</template>