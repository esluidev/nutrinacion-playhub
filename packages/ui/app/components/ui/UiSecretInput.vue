<template>
  <!-- La clave de la cuenta, que puede ser un PIN de 6 dígitos o una contraseña (`utils/secret.ts`). Arriba, el selector
       dice cuál se está escribiendo (siempre a la vista, no una opción escondida); debajo, el campo que le toca: las
       casillas del PIN, con el teclado numérico, o el campo de contraseña, con el teclado completo. Al cambiar de tipo
       se borra lo escrito. La contraseña lleva su ojo para verla y, si hace falta decir algo de ella, va dentro del
       campo (`placeholder`), no en una línea más. Entre el selector y el campo hay el mismo aire que entre dos campos.
       Es el campo para entrar; para elegir una clave nueva, que se escribe dos veces, está `UiSecretCreate`.
       `hideKind` quita el selector cuando ya lo lleva quien lo usa. -->
  <div :class="!hideKind && 'pt-1'">
    <UiTabs
      v-if="!hideKind"
      class="mb-5"
      :items="kinds"
      :model-value="kind"
      :label="labels.secretKind"
      @update:model-value="change"
    />
    <UiPinInput
      v-if="kind === 'pin'"
      :id="id"
      :label="label"
      :aria-label="labels.pin"
      :model-value="modelValue"
      :autocomplete="autocomplete"
      :disabled="disabled"
      :error="error"
      :hint="hint"
      @update:model-value="(v) => emit('update:modelValue', v)"
      @complete="(v) => emit('complete', v)"
    />
    <div v-else>
      <label v-if="label" :for="inputId" class="field-label">{{ label }}</label>
      <div class="field-with-action">
        <input
          :id="inputId"
          class="field"
          :type="shown ? 'text' : 'password'"
          :value="modelValue"
          :placeholder="placeholder"
          :disabled="disabled"
          :autocomplete="autocomplete"
          autocapitalize="off"
          spellcheck="false"
          :aria-label="label ? undefined : (placeholder || labels.password)"
          :aria-invalid="!!error || undefined"
          :aria-describedby="error || hint ? `${inputId}-help` : undefined"
          @input="emit('update:modelValue', ($event.target as HTMLInputElement).value)"
        >
        <button
          type="button"
          class="field-action"
          :aria-label="shown ? labels.hideSecret : labels.showSecret"
          :title="shown ? labels.hideSecret : labels.showSecret"
          :aria-pressed="shown"
          :disabled="disabled"
          @click="shown = !shown"
        >
          <UiIcon :name="shown ? 'eye-off' : 'eye'" />
        </button>
      </div>
      <p v-if="error" :id="`${inputId}-help`" class="field-error">{{ error }}</p>
      <p v-else-if="hint" :id="`${inputId}-help`" class="field-help">{{ hint }}</p>
    </div>
  </div>
</template>

<script setup lang="ts">
import type { SecretKind } from '../../utils/secret'

const props = withDefaults(defineProps<{
  id?: string
  label?: string
  modelValue?: string
  kind: SecretKind
  hideKind?: boolean
  // Lo que hay que saber de la contraseña, dentro del campo («Mínimo 6 caracteres», «Repite la contraseña»).
  placeholder?: string
  disabled?: boolean
  error?: string
  hint?: string
  // `current-password` al entrar; `new-password` al elegir la clave.
  autocomplete?: string
}>(), {
  modelValue: '',
  autocomplete: 'current-password',
})

const emit = defineEmits<{ 'update:modelValue': [value: string], 'update:kind': [kind: SecretKind], 'complete': [value: string] }>()

const labels = useUiLabels()
const autoId = useId()
const inputId = computed(() => props.id ?? autoId)
// La contraseña, a la vista o no: lo decide su ojo. Al cambiar de tipo vuelve a taparse.
const shown = ref(false)
watch(() => props.kind, () => { shown.value = false })
const kinds = computed(() => [
  { value: 'pin', label: labels.value.pin },
  { value: 'password', label: labels.value.password },
])

function change(value: string) {
  if (value === props.kind) return
  emit('update:modelValue', '')
  emit('update:kind', value as SecretKind)
}
</script>
