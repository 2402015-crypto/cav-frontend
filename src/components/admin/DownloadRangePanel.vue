<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import { registerAuditExport } from '@/services/api/auditoria'
import { createExcelBlob, createPdfBlob, downloadBlob } from '@/utils/reportExport'

const props = defineProps({
  title: { type: String, default: 'Descargar registros' },
  description: { type: String, default: 'Selecciona un rango de fechas de registro.' },
  filePrefix: { type: String, default: 'registros' },
  exportMode: { type: String, default: 'access' },
  loadRecords: { type: Function, required: true },
  fixedDate: { type: String, default: '' },
  compact: { type: Boolean, default: false },
  hideClear: { type: Boolean, default: false },
})

const emit = defineEmits(['range-change'])
const fromDate = ref('')
const toDate = ref('')
const activeDateField = ref('')
const calendarMonth = ref(new Date())
const exporting = ref(false)
const errorMessage = ref('')
watch(() => props.fixedDate, (fixedDate) => {
  if (fixedDate) {
    fromDate.value = fixedDate
    toDate.value = fixedDate
  }
}, { immediate: true })
const calendarTitle = computed(() => calendarMonth.value.toLocaleDateString('es-MX', { month: 'long', year: 'numeric' }))
const weekdayLabels = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sa', 'Do']
const calendarDays = computed(() => {
  const year = calendarMonth.value.getFullYear()
  const month = calendarMonth.value.getMonth()
  const offset = (new Date(year, month, 1).getDay() + 6) % 7
  const totalDays = new Date(year, month + 1, 0).getDate()
  return [...Array(offset).fill(null), ...Array.from({ length: totalDays }, (_, index) => index + 1)]
})
const hasDateRange = computed(() => Boolean(fromDate.value && toDate.value && !errorMessage.value))

function dateDisplay(value) {
  if (!value) return 'dd/mm/aaaa'
  const [year, month, day] = value.split('-')
  return `${day}/${month}/${year}`
}

function clearDateRange() {
  if (props.fixedDate) {
    fromDate.value = props.fixedDate
    toDate.value = props.fixedDate
    activeDateField.value = ''
    errorMessage.value = ''
    emit('range-change', { desde: props.fixedDate, hasta: props.fixedDate })
    return
  }
  fromDate.value = ''
  toDate.value = ''
  activeDateField.value = ''
  errorMessage.value = ''
  emit('range-change', {})
}

function openCalendar(field) {
  activeDateField.value = field
  const value = field === 'from' ? fromDate.value : toDate.value
  calendarMonth.value = value ? new Date(`${value}T00:00:00`) : new Date()
}

function changeCalendarMonth(amount) {
  calendarMonth.value = new Date(calendarMonth.value.getFullYear(), calendarMonth.value.getMonth() + amount, 1)
}

function selectDate(day) {
  if (!day) return
  const year = calendarMonth.value.getFullYear()
  const month = String(calendarMonth.value.getMonth() + 1).padStart(2, '0')
  const date = `${year}-${month}-${String(day).padStart(2, '0')}`
  if (activeDateField.value === 'to' && fromDate.value && date < fromDate.value) return
  if (activeDateField.value === 'from') fromDate.value = date
  else toDate.value = date
  activeDateField.value = ''
  validateDates()
  if (!errorMessage.value) emit('range-change', { desde: fromDate.value, hasta: toDate.value })
}

function validateDates() {
  errorMessage.value = fromDate.value && toDate.value && toDate.value < fromDate.value
    ? 'La fecha Hasta no puede ser anterior a la fecha Desde.'
    : ''
}

function isSelected(day) {
  if (!day) return false
  const year = calendarMonth.value.getFullYear()
  const month = String(calendarMonth.value.getMonth() + 1).padStart(2, '0')
  const date = `${year}-${month}-${String(day).padStart(2, '0')}`
  return date === (activeDateField.value === 'from' ? fromDate.value : toDate.value)
}

function isDisabled(day) {
  if (!day || activeDateField.value !== 'to' || !fromDate.value) return false
  const year = calendarMonth.value.getFullYear()
  const month = String(calendarMonth.value.getMonth() + 1).padStart(2, '0')
  return `${year}-${month}-${String(day).padStart(2, '0')}` < fromDate.value
}

function formatDate(value) {
  return value ? new Date(value).toLocaleString('es-MX') : '—'
}

function exportValue(value, fallback = 'N/A') {
  return value === null || value === undefined || String(value).trim() === '' ? fallback : value
}

function typeLabel(value) {
  const normalized = (value || '').toLowerCase()
  if (normalized.includes('transport')) return 'Transportadora'
  if (normalized.includes('taxi')) return 'Taxi'
  if (normalized.includes('proveedor')) return 'Proveedor'
  return 'Colaborador'
}

function auditId(value) {
  return value === null || value === undefined ? 'N/A' : `RE-${String(value).padStart(4, '0')}`
}

async function exportRecords(format) {
  if (!hasDateRange.value || exporting.value) return
  validateDates()
  if (errorMessage.value) return
  exporting.value = true
  errorMessage.value = ''
  try {
    const records = await props.loadRecords({ desde: fromDate.value, hasta: toDate.value })
    const isAudit = props.exportMode === 'audit'
    const columns = isAudit
      ? [
          { key: 'id', label: 'ID', width: 14 },
          { key: 'usuario', label: 'Usuario', width: 24 },
          { key: 'accion', label: 'Acción', width: 48 },
          { key: 'fecha', label: 'Fecha', width: 16 },
          { key: 'hora', label: 'Hora', width: 14 },
        ]
      : [
          { key: 'placa', label: 'Placa', width: 15 },
          { key: 'conductor', label: 'Conductor', width: 26 },
          { key: 'empresa', label: 'Empresa', width: 28 },
          { key: 'tipo', label: 'Tipo', width: 18 },
          { key: 'entrada', label: 'Entrada', width: 22 },
          { key: 'salida', label: 'Salida', width: 22 },
        ]
    const rows = isAudit
      ? records.map(record => ({
          id: auditId(record.id),
          usuario: exportValue(record.usuario),
          accion: exportValue(record.descripcion || record.accion),
          fecha: record.fecha ? new Date(record.fecha).toLocaleDateString('es-MX') : 'N/A',
          hora: record.fecha ? new Date(record.fecha).toLocaleTimeString('es-MX') : 'N/A',
        }))
      : records.map(record => ({
          placa: exportValue(record.placa),
          conductor: exportValue(record.conductor),
          empresa: exportValue(record.empresa || record.transportadora),
          tipo: typeLabel(record.tipoVisitante),
          entrada: formatDate(record.fechaEntrada || record.entrada),
          salida: formatDate(record.fechaSalida || record.salida),
        }))
    const filename = `${props.filePrefix}-${fromDate.value}-${toDate.value}.${format === 'excel' ? 'xlsx' : 'pdf'}`
    const blob = format === 'excel'
      ? await createExcelBlob({ columns, rows, sheetName: isAudit ? 'Bitácora' : 'Registros' })
      : await createPdfBlob({
          title: props.title,
          period: `${fromDate.value} a ${toDate.value}`,
          columns,
          rows,
        })
    downloadBlob(blob, filename)
    await registerAuditExport(`Exportó reporte ${props.title} del ${fromDate.value} al ${toDate.value} en formato ${format.toUpperCase()}.`)
  } catch (error) {
    errorMessage.value = error.response?.data?.message || 'No fue posible generar la descarga.'
  } finally {
    exporting.value = false
  }
}

function closeCalendarOnOutsideClick(event) {
  if (!event.target.closest('.admin-history-date-field')) activeDateField.value = ''
}

document.addEventListener('click', closeCalendarOnOutsideClick)
onBeforeUnmount(() => document.removeEventListener('click', closeCalendarOnOutsideClick))
</script>

<template>
  <section class="admin-history-panel admin-history-download" :class="{ 'admin-history-download--compact': compact }">
    <div v-if="compact" class="admin-history-download__compact-copy">
      <span class="admin-history-download__icon">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 3h9l4 4v14H6zM15 3v5h5M9 13h6M9 17h6" /></svg>
      </span>
      <h2>{{ title }}</h2>
    </div>
    <div v-if="!compact" class="admin-history-download__copy">
      <span class="admin-history-download__icon"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 3h9l4 4v14H6zM15 3v5h5M9 13h6M9 17h6" /></svg></span>
      <div><h2>{{ title }}</h2><p>{{ description }}</p></div>
    </div>
    <div v-if="!fixedDate && !compact" class="admin-history-date-fields">
      <div class="admin-history-date-field"><label>DESDE</label><button class="admin-history-date-input" :class="{ 'admin-history-date-input--placeholder': !fromDate }" type="button" @click="openCalendar('from')"><span>{{ dateDisplay(fromDate) }}</span><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="5" width="16" height="15" rx="2" /><path d="M8 3v4m8-4v4M4 10h16" /></svg></button><div v-if="activeDateField === 'from'" class="admin-history-calendar"><header><button type="button" @click="changeCalendarMonth(-1)">‹</button><strong>{{ calendarTitle }}</strong><button type="button" @click="changeCalendarMonth(1)">›</button></header><div class="admin-history-calendar__weekdays"><span v-for="day in weekdayLabels" :key="day">{{ day }}</span></div><div class="admin-history-calendar__days"><button v-for="(day, index) in calendarDays" :key="`${day}-${index}`" type="button" :disabled="!day" :class="{ 'is-selected': isSelected(day) }" @click="selectDate(day)">{{ day || '' }}</button></div></div></div>
      <div class="admin-history-date-field"><label>HASTA</label><button class="admin-history-date-input" :class="{ 'admin-history-date-input--placeholder': !toDate }" type="button" @click="openCalendar('to')"><span>{{ dateDisplay(toDate) }}</span><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="5" width="16" height="15" rx="2" /><path d="M8 3v4m8-4v4M4 10h16" /></svg></button><div v-if="activeDateField === 'to'" class="admin-history-calendar"><header><button type="button" @click="changeCalendarMonth(-1)">‹</button><strong>{{ calendarTitle }}</strong><button type="button" @click="changeCalendarMonth(1)">›</button></header><div class="admin-history-calendar__weekdays"><span v-for="day in weekdayLabels" :key="day">{{ day }}</span></div><div class="admin-history-calendar__days"><button v-for="(day, index) in calendarDays" :key="`${day}-${index}`" type="button" :disabled="!day || isDisabled(day)" :class="{ 'is-selected': isSelected(day) }" @click="selectDate(day)">{{ day || '' }}</button></div></div></div>
    </div>
    <div class="admin-history-download__actions">
      <button v-if="!hideClear" class="admin-history-download__clear" type="button" :disabled="(!fromDate && !toDate) || exporting" @click="clearDateRange">Limpiar</button>
      <button type="button" :disabled="!hasDateRange || exporting" @click="exportRecords('pdf')">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 3h9l4 4v14H6zM15 3v5h5M9 13h6M9 17h4" /></svg>
        PDF
      </button>
      <button type="button" :disabled="!hasDateRange || exporting" @click="exportRecords('excel')">▤ Excel</button>
    </div>
    <p v-if="errorMessage" class="admin-history-feedback admin-history-feedback--error">{{ errorMessage }}</p>
  </section>
</template>
