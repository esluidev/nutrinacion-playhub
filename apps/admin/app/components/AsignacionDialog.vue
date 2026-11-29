<template>
  <!-- «Agendar» una asignación desde el detalle del taller (tarea 028), por el educador: su día dentro del plazo, su
       hora, su lugar, su espacio, su audiencia y cuántos se esperan. Lo que el taller fija para todas no se pide (lo pone
       la base). La base dice si algo no cabe: fuera del plazo, o el educador ya tiene otro taller a esa hora. -->
  <UiDialog :open="open" :title="t('assignments.scheduleTitle', { nombre: asignacion?.nombre ?? '' })" @update:open="(v) => emit('update:open', v)">
    <div v-if="workshop && asignacion" class="grid grid-cols-1 gap-5 sm:grid-cols-2">
      <UiInput
        v-if="!workshop.fijado.fecha"
        v-model="form.fecha"
        type="date"
        :label="t('wizard.fDate')"
        :min="workshop.date || undefined"
        :max="workshop.dateEnd || undefined"
        :hint="workshop.date ? t('assignments.withinTerm', { desde: fechaCorta(workshop.date, locale), hasta: fechaCorta(workshop.dateEnd, locale) }) : undefined"
        required
      />
      <UiInput v-if="!workshop.fijado.hora" v-model="form.hora" type="time" :label="t('wizard.fStart')" required />
      <LugarSelector v-if="!workshop.fijado.lugar" v-model="form.lugarId" />
      <UiInput v-if="!workshop.fijado.espacio" v-model="form.espacio" :label="t('wizard.fSpace')" :placeholder="t('wizard.fSpacePh')" optional />
      <AudienciaSelector v-if="!workshop.fijado.audiencia" v-model="form.audienciaId" />
      <UiInput v-if="!workshop.fijado.asistentes" v-model="form.asistentes" type="number" min="0" :label="t('wizard.fCapacity')" optional />
    </div>
    <template #actions>
      <UiButton tone="neutral" @click="emit('update:open', false)">{{ t('common.cancel') }}</UiButton>
      <UiButton icon="check" :loading="guardando" @click="guardar">{{ t('assignments.schedule') }}</UiButton>
    </template>
  </UiDialog>
</template>

<script setup lang="ts">
import type { Workshop } from '~/composables/useWorkshops'

const props = defineProps<{ open: boolean, workshop: Workshop | undefined, asignacionId: number | null }>()
const emit = defineEmits<{ 'update:open': [value: boolean] }>()

const { t, locale } = useT()
const { toast } = useToast()
const { agendarAsignacion } = useWorkshops()

const asignacion = computed(() => props.workshop?.asignados.find(a => a.asignacionId === props.asignacionId))
const form = reactive({ fecha: '', hora: '', lugarId: null as number | null, espacio: '', audienciaId: null as number | null, asistentes: '' })

// Al abrirlo, lo que ya tiene.
watch(() => props.open, (abierto) => {
  const a = asignacion.value
  if (!abierto || !a) return
  form.fecha = a.fecha ?? ''
  form.hora = a.horaInicio
  form.lugarId = a.lugarId
  form.espacio = a.espacio
  form.audienciaId = a.audienciaId
  form.asistentes = a.asistentesEstimados === null ? '' : String(a.asistentesEstimados)
})

const guardando = ref(false)
async function guardar() {
  if (!props.asignacionId) return
  guardando.value = true
  const { error } = await agendarAsignacion(props.asignacionId, {
    fecha: form.fecha,
    horaInicio: form.hora,
    lugarId: form.lugarId,
    espacio: form.espacio,
    audienciaId: form.audienciaId,
    asistentes: form.asistentes === '' ? null : Number(form.asistentes),
  })
  guardando.value = false
  if (error) {
    toast.error(error)
    return
  }
  toast.success(t('assignments.scheduled'))
  emit('update:open', false)
}
</script>
