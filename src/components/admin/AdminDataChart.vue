<script setup>
import { computed } from 'vue'

const props = defineProps({
  type: { type: String, required: true },
  categories: { type: Array, default: () => [] },
  data: { type: Array, default: () => [] },
  labels: { type: Array, default: () => [] },
  colors: { type: Array, default: () => [] },
  color: { type: String, default: '#8fbead' },
  max: { type: Number, default: 0 },
})

const plot = { left: 54, right: 780, top: 24, bottom: 258 }
const lineMax = computed(() => Math.max(1, Number(props.max) || 0, ...props.data.map(value => Number(value) || 0)))
const linePoints = computed(() => props.data.map((value, index) => ({
  x: props.data.length < 2
    ? (plot.left + plot.right) / 2
    : plot.left + index * (plot.right - plot.left) / (props.data.length - 1),
  y: plot.bottom - (Math.max(0, Number(value) || 0) / lineMax.value) * (plot.bottom - plot.top),
  value: Number(value) || 0,
})))
const linePath = computed(() => linePoints.value
  .map((point, index) => `${index ? 'L' : 'M'} ${point.x} ${point.y}`)
  .join(' '))
const areaPath = computed(() => linePoints.value.length
  ? `${linePath.value} L ${linePoints.value.at(-1).x} ${plot.bottom} L ${linePoints.value[0].x} ${plot.bottom} Z`
  : '')
const labelStep = computed(() => Math.max(1, Math.ceil(props.categories.length / 7)))
const bars = computed(() => {
  const maximum = Math.max(1, Number(props.max) || 0, ...props.data.map(value => Number(value) || 0))
  const visibleCount = Math.min(props.data.length, 8)
  const rowHeight = (plot.bottom - plot.top) / Math.max(visibleCount, 1)
  return props.data.slice(0, visibleCount).map((value, index) => ({
    label: String(props.categories[index] ?? ''),
    value: Math.max(0, Number(value) || 0),
    y: plot.top + index * rowHeight + rowHeight * 0.18,
    height: rowHeight * 0.56,
    width: (Math.max(0, Number(value) || 0) / maximum) * 475,
  }))
})
const donutSegments = computed(() => {
  const values = props.data.map(value => Math.max(0, Number(value) || 0))
  const total = values.reduce((sum, value) => sum + value, 0)
  const circumference = 2 * Math.PI * 94
  let offset = 0
  return values.map((value, index) => {
    const length = total ? circumference * value / total : 0
    const segment = {
      label: String(props.labels[index] ?? ''),
      value,
      color: props.colors[index % Math.max(props.colors.length, 1)] || props.color,
      dashArray: `${length} ${circumference - length}`,
      dashOffset: -offset,
    }
    offset += length
    return segment
  })
})
const hasValues = computed(() => props.data.some(value => Number(value) > 0))
</script>

<template>
  <svg
    v-if="type === 'area'"
    class="admin-data-chart"
    viewBox="0 0 800 310"
    role="img"
    aria-label="Gráfica de tendencia"
  >
    <g v-for="tick in 5" :key="tick">
      <line :x1="plot.left" :x2="plot.right" :y1="plot.top + (tick - 1) * (plot.bottom - plot.top) / 4" :y2="plot.top + (tick - 1) * (plot.bottom - plot.top) / 4" class="admin-data-chart__grid" />
      <text x="44" :y="plot.bottom - (tick - 1) * (plot.bottom - plot.top) / 4 + 4" text-anchor="end" class="admin-data-chart__axis">{{ Math.round(lineMax * (tick - 1) / 4) }}</text>
    </g>
    <path v-if="hasValues" :d="areaPath" :fill="color" fill-opacity=".12" />
    <path v-if="hasValues" :d="linePath" :stroke="color" class="admin-data-chart__line" />
    <g v-for="(point, index) in linePoints" :key="`${index}-${categories[index]}`">
      <circle :cx="point.x" :cy="point.y" r="3" :fill="color"><title>{{ categories[index] }}: {{ point.value }}</title></circle>
      <text v-if="index % labelStep === 0 || index === linePoints.length - 1" :x="point.x" y="286" text-anchor="middle" class="admin-data-chart__axis">{{ categories[index] }}</text>
    </g>
    <text v-if="!hasValues" x="400" y="155" text-anchor="middle" class="admin-data-chart__empty">Sin datos para mostrar</text>
  </svg>

  <svg
    v-else-if="type === 'bar'"
    class="admin-data-chart"
    viewBox="0 0 800 310"
    role="img"
    aria-label="Gráfica de registros por proveedor"
  >
    <g v-for="tick in 3" :key="tick">
      <line :x1="205 + (tick - 1) * 237.5" :x2="205 + (tick - 1) * 237.5" :y1="plot.top" :y2="plot.bottom" class="admin-data-chart__grid" />
      <text :x="205 + (tick - 1) * 237.5" y="286" text-anchor="middle" class="admin-data-chart__axis">{{ Math.round(max * (tick - 1) / 2) }}</text>
    </g>
    <g v-for="bar in bars" :key="bar.label">
      <text x="194" :y="bar.y + bar.height * .76" text-anchor="end" class="admin-data-chart__axis">
        <title>{{ bar.label }}</title>{{ bar.label.length > 24 ? `${bar.label.slice(0, 21)}…` : bar.label }}
      </text>
      <rect x="205" :y="bar.y" :width="bar.width" :height="bar.height" rx="4" :fill="color"><title>{{ bar.label }}: {{ bar.value }}</title></rect>
      <text :x="Math.min(212 + bar.width, 760)" :y="bar.y + bar.height * .76" class="admin-data-chart__axis">{{ bar.value }}</text>
    </g>
    <text v-if="!hasValues" x="400" y="155" text-anchor="middle" class="admin-data-chart__empty">Sin datos para mostrar</text>
  </svg>

  <svg
    v-else
    class="admin-data-chart admin-data-chart--donut"
    viewBox="0 0 400 330"
    role="img"
    aria-label="Gráfica de distribución de accesos"
  >
    <circle cx="200" cy="158" r="94" fill="none" stroke="#373a39" stroke-width="36" />
    <circle
      v-for="segment in donutSegments"
      :key="segment.label"
      cx="200"
      cy="158"
      r="94"
      fill="none"
      :stroke="segment.color"
      stroke-width="36"
      :stroke-dasharray="segment.dashArray"
      :stroke-dashoffset="segment.dashOffset"
      transform="rotate(-90 200 158)"
    >
      <title>{{ segment.label }}: {{ segment.value }}</title>
    </circle>
    <text v-if="!hasValues" x="200" y="163" text-anchor="middle" class="admin-data-chart__empty">Sin datos</text>
  </svg>
</template>

<style scoped>
.admin-data-chart {
  display: block;
  width: 100%;
  height: 310px;
  overflow: visible;
}

.admin-data-chart--donut {
  height: 330px;
}

.admin-data-chart__grid {
  stroke: #4b4642;
  stroke-dasharray: 4;
  stroke-width: 1;
}

.admin-data-chart__line {
  fill: none;
  stroke-width: 3;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.admin-data-chart__axis,
.admin-data-chart__empty {
  fill: #adabaa;
  font-family: inherit;
  font-size: 11px;
}

.admin-data-chart__empty {
  fill: #8f8984;
  font-size: 13px;
}
</style>
