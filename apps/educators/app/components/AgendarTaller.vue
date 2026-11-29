<template>
  <!-- Agendar un taller de su grupo (tarea 028): su día dentro del plazo, su hora, su lugar (de los de su organización; el
       último donde dio un taller, primero), su espacio («Salón de clase»), su audiencia y cuántos espera. Solo pide lo que
       el taller deja libre: lo que fija la organización ya viene puesto. La base dice si no cabe (fuera del plazo, o ya
       tiene otro taller a esa hora) y su mensaje sale en el formulario. Sirve también para cambiarlo mientras no lo
       empiece. -->
  <UiDialog :open="open" :title="t('agenda.titulo')" split @update:open="(v) => { if (!v) emit('close') }">
    <form :id="formId" class="flex flex-col gap-5" novalidate @submit.prevent="guardar">
      <p class="ui-text">{{ taller.titulo }}</p>
      <UiInput
        v-if="!fijado.fecha"
        v-model="form.fecha"
        type="date"
        :label="t('agenda.fecha')"
        :min="desde"
        :max="taller.plazo?.hasta"
        :hint="taller.plazo ? t('agenda.plazo', { dias: rangoDeDias(taller.plazo.desde, taller.plazo.hasta, locale) }) : undefined"
        :error="intentado && !form.fecha ? t('agenda.falta') : undefined"
        required
      />
      <UiInput
        v-if="!fijado.hora"
        v-model="form.horaInicio"
        type="time"
        :label="t('agenda.hora')"
        :error="intentado && !form.horaInicio ? t('agenda.falta') : undefined"
        required
      />
      <UiSelect
        v-if="!fijado.lugar"
        v-model="lugarModel"
        :options="opcionesLugar"
        :label="t('agenda.lugar')"
        :placeholder="t('agenda.elegirLugar')"
        :error="intentado && !form.lugarId ? t('agenda.falta') : undefined"
      />
      <UiAlert v-if="!fijado.lugar && opciones && !opciones.lugares.length" tone="warning">{{ t('agenda.sinLugares') }}</UiAlert>
      <UiInput v-if="!fijado.espacio" v-model="form.espacio" :label="t('agenda.espacio')" :placeholder="t('agenda.espacioPh')" optional />
      <UiSelect
        v-if="!fijado.audiencia"
        v-model="audienciaModel"
        :options="opcionesAudiencia"
        :label="t('agenda.audiencia')"
        :placeholder="t('agenda.elegirAudiencia')"
        :error="intentado && !form.audienciaId ? t('agenda.falta') : undefined"
      />
      <UiInput v-if="!fijado.asistentes" v-model="esperados" type="number" min="0" :label="t('agenda.esperados')" optional />
      <UiAlert v-if="error" tone="coral">{{ error }}</UiAlert>
    </form>

    <template #actions>
      <UiButton tone="neutral" @click="emit('close')">{{ t('kit.cancel') }}</UiButton>
      <UiButton type="submit" :form="formId" icon="check" :loading="enviando">{{ t('agenda.guardar') }}</UiButton>
    </template>
  </UiDialog>
</template>

<script setup lang="ts">
import type { OpcionesDeAgenda } from '~/composables/useTalleres'
import { rangoDeDias } from '~/utils/fechas'
import { diaRelativo } from '~/utils/talleres'
import type { Taller } from '~/utils/talleres'

const props = defineProps<{ open: boolean, taller: Taller }>()
const emit = defineEmits<{ close: [] }>()

const { t, locale } = useT()
const { toast } = useToast()
const { opcionesDeAgenda, agendar } = useTalleres()
const formId = useId()

// Sin `fijado` (no debería pasar), se pide todo.
const fijado = computed(() => props.taller.fijado ?? { fecha: false, hora: false, lugar: false, espacio: false, audiencia: false, asistentes: false })
// Desde hoy, dentro del plazo.
const desde = computed(() => [props.taller.plazo?.desde ?? '', diaRelativo(0)].sort().at(-1))

const form = reactive({ fecha: '', horaInicio: '', lugarId: null as number | null, espacio: '', audienciaId: null as number | null })
const esperados = ref('')
const opciones = ref<OpcionesDeAgenda | null>(null)
const intentado = ref(false)
const enviando = ref(false)
const error = ref('')

// UiSelect habla en string o número.
const lugarModel = computed({
  get: () => form.lugarId,
  set: v => (form.lugarId = typeof v === 'number' ? v : v ? Number(v) : null),
})
const audienciaModel = computed({
  get: () => form.audienciaId,
  set: v => (form.audienciaId = typeof v === 'number' ? v : v ? Number(v) : null),
})
// El último lugar donde dio un taller, primero.
const opcionesLugar = computed(() => {
  const lugares = [...(opciones.value?.lugares ?? [])]
  const ultimo = opciones.value?.ultimoLugarId
  lugares.sort((a, b) => Number(b.id === ultimo) - Number(a.id === ultimo))
  return lugares.map(l => ({ value: l.id, label: l.comunidad ? `${l.nombre} · ${l.comunidad}` : l.nombre }))
})
const opcionesAudiencia = computed(() => (opciones.value?.audiencias ?? []).map(a => ({ value: a.id, label: a.nombre })))

// Al abrirlo, lo que ya tiene (y, sin lugar, el último donde dio un taller).
watch(() => props.open, async (abierto) => {
  if (!abierto) return
  intentado.value = false
  error.value = ''
  form.fecha = props.taller.fecha
  form.horaInicio = props.taller.horaInicio
  form.lugarId = props.taller.agenda?.lugarId ?? null
  form.espacio = props.taller.agenda?.espacio ?? ''
  form.audienciaId = props.taller.agenda?.audienciaId ?? null
  esperados.value = props.taller.asistentesEstimados === null ? '' : String(props.taller.asistentesEstimados)
  opciones.value = await opcionesDeAgenda(props.taller.id)
  if (!form.lugarId && opciones.value?.ultimoLugarId) form.lugarId = opciones.value.ultimoLugarId
}, { immediate: true })

async function guardar() {
  intentado.value = true
  error.value = ''
  const f = fijado.value
  if ((!f.fecha && !form.fecha) || (!f.hora && !form.horaInicio) || (!f.lugar && !form.lugarId) || (!f.audiencia && !form.audienciaId)) return
  enviando.value = true
  const fallo = await agendar(props.taller.id, {
    ...form,
    asistentesEstimados: esperados.value === '' ? null : Number(esperados.value),
  })
  enviando.value = false
  if (fallo !== null) {
    error.value = fallo || t('agenda.error')
    return
  }
  toast.success(t('agenda.guardado'))
  emit('close')
}
</script>
