<template>
  <!-- Elegir la clave de una cuenta (al crearla, al aceptar una invitación, al recuperarla o al cambiarla): el selector
       «PIN / Contraseña» y la clave escrita dos veces, para asegurar que la primera se escribió bien (Luis, 2026-11-28:
       repetirla «es válido»; lo malo era el diseño, con una fila de casillas para cada vez).
         · El PIN se repite en las mismas casillas: se escribe, las casillas se vacían y piden «Repite tu PIN»; si
           coincide quedan en lima, y si no, se empieza de nuevo. En pantalla hay siempre una sola fila de casillas.
         · La contraseña son dos campos, cada uno con su ojo.
       Poco texto y con aire (Luis, 2026-11-28: «tanto texto… el UI no respira»): lo que hay que saber de cada campo
       va dentro de él (su marcador: «Mínimo 6 caracteres», «Repite la contraseña»), no en una etiqueta ni en una
       línea de ayuda; las casillas solo llevan su título, que dice en qué momento va; y el selector queda a 24 px de
       lo de debajo y los dos campos a 20 px uno del otro (un campo mide 4 px más que su caja, por su base). Bajo las casillas se guarda la línea del aviso, para que lo de
       debajo no salte.
       `v-model` es la clave ya confirmada: vacío mientras no lo esté. Antes de guardar, el formulario llama a
       `check()`, que dice si está y, si no, enseña qué falta. `error` es el rechazo de quien la guarda («debe ser
       distinta de la actual»). -->
  <div class="pt-1">
    <UiTabs class="mb-6" :items="kinds" :model-value="kind" :label="labels.secretKind" @update:model-value="change" />

    <div v-if="kind === 'pin'" @keydown="onKey">
      <UiPinInput
        ref="pin"
        :label="fase === 'repetir' ? labels.pinRepeat : fase === 'listo' ? labels.pinReady : labels.pinNew"
        :model-value="actual"
        :autocomplete="'new-password'"
        :disabled="disabled"
        :ok="fase === 'listo'"
        :error="aviso || error"
        :hint="SIN_AVISO"
        @update:model-value="onPin"
      />
    </div>

    <div v-else class="space-y-6">
      <UiSecretInput
        v-model="primera"
        kind="password"
        hide-kind
        autocomplete="new-password"
        :placeholder="labels.passwordHint"
        :disabled="disabled"
        :error="avisoPrimera || error"
      />
      <UiSecretInput
        v-model="segunda"
        kind="password"
        hide-kind
        autocomplete="new-password"
        :placeholder="labels.passwordRepeat"
        :disabled="disabled"
        :error="avisoSegunda"
      />
    </div>
  </div>
</template>

<script setup lang="ts">
import { PIN_LENGTH, secretValid } from '../../utils/secret'
import type { SecretKind } from '../../utils/secret'

const props = withDefaults(defineProps<{
  modelValue?: string
  kind: SecretKind
  disabled?: boolean
  error?: string
}>(), {
  modelValue: '',
})

const emit = defineEmits<{ 'update:modelValue': [value: string], 'update:kind': [kind: SecretKind] }>()

const labels = useUiLabels()
// Sin aviso, su línea se queda (un espacio duro): al salir uno, lo de debajo no salta.
const SIN_AVISO = '\u00A0'
const kinds = computed(() => [
  { value: 'pin', label: labels.value.pin },
  { value: 'password', label: labels.value.password },
])

// ── El PIN: elegirlo y repetirlo en las mismas casillas ─────────────────────────
const pin = ref<{ focus: () => void } | null>(null)
const fase = ref<'elegir' | 'repetir' | 'listo'>('elegir')
const actual = ref('')
let primero = ''
const aviso = ref('')
// Entre escribir el último dígito y vaciar las casillas pasa un instante, para que se vea completo.
let pausa: ReturnType<typeof setTimeout> | undefined

function empezar() {
  clearTimeout(pausa)
  pausa = undefined
  primero = ''
  actual.value = ''
  fase.value = 'elegir'
  if (props.modelValue) emit('update:modelValue', '')
}

function onPin(valor: string) {
  if (pausa) return
  // Ya confirmado: tocar las casillas es querer otro PIN.
  if (fase.value === 'listo') {
    if (valor === actual.value) return
    empezar()
    return
  }
  actual.value = valor
  if (valor) aviso.value = ''
  if (valor.length < PIN_LENGTH) return

  if (fase.value === 'elegir') {
    pausa = setTimeout(() => {
      pausa = undefined
      primero = valor
      actual.value = ''
      fase.value = 'repetir'
    }, 220)
    return
  }
  if (valor === primero) {
    fase.value = 'listo'
    emit('update:modelValue', valor)
    return
  }
  pausa = setTimeout(() => {
    empezar()
    aviso.value = labels.value.pinMismatch
  }, 220)
}

// Borrar con las casillas vacías, al repetir, vuelve a elegirlo.
function onKey(evento: KeyboardEvent) {
  if (evento.key === 'Backspace' && fase.value === 'repetir' && !actual.value && !pausa) empezar()
}

// ── La contraseña: dos campos ───────────────────────────────────────────────────
const primera = ref('')
const segunda = ref('')
const avisoPrimera = ref('')
const avisoSegunda = ref('')

watch([primera, segunda], ([a, b]) => {
  if (a) avisoPrimera.value = ''
  if (b) avisoSegunda.value = ''
  const lista = secretValid('password', a) && a === b ? a : ''
  if (lista !== props.modelValue) emit('update:modelValue', lista)
})

// ── De un tipo a otro, y desde fuera ────────────────────────────────────────────
function reset() {
  aviso.value = avisoPrimera.value = avisoSegunda.value = ''
  primera.value = segunda.value = ''
  empezar()
}

function change(valor: string) {
  if (valor === props.kind) return
  reset()
  emit('update:kind', valor as SecretKind)
}

/** Si la clave ya está elegida y repetida; si no, enseña qué falta en su campo. */
function check(): boolean {
  if (props.kind === 'pin') {
    if (fase.value === 'listo') return true
    aviso.value = fase.value === 'repetir' ? labels.value.pinRepeatMissing : labels.value.pinInvalid
    pin.value?.focus()
    return false
  }
  avisoPrimera.value = avisoSegunda.value = ''
  if (!secretValid('password', primera.value)) avisoPrimera.value = labels.value.passwordInvalid
  else if (primera.value !== segunda.value) avisoSegunda.value = labels.value.passwordMismatch
  return !avisoPrimera.value && !avisoSegunda.value
}

onBeforeUnmount(() => clearTimeout(pausa))

defineExpose({ check, reset })
</script>
