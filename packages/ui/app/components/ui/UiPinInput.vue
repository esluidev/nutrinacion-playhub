<template>
  <!-- Un PIN: una casilla por dígito. Se escribe en un solo campo real, transparente y puesto encima de las casillas,
       así que el teclado numérico, pegar el PIN entero, borrar y el autocompletado son los del navegador; las casillas
       solo lo dibujan. La que toca escribir se marca como un campo con el foco. `masked` enseña puntos (un PIN); sin
       él, los dígitos. `ok` las deja en lima: el PIN ya está confirmado (`UiSecretCreate`). -->
  <div>
    <label v-if="label" :for="inputId" class="field-label">{{ label }}</label>
    <div class="pin-input" :style="{ '--pin-length': length }" :data-invalid="!!error || undefined" :data-ok="(ok && !error) || undefined" :data-disabled="disabled || undefined">
      <input
        :id="inputId"
        ref="input"
        class="pin-input-native"
        :type="masked ? 'password' : 'text'"
        inputmode="numeric"
        pattern="[0-9]*"
        :value="digits"
        :disabled="disabled"
        :autocomplete="autocomplete"
        :aria-label="label ? undefined : ariaLabel"
        :aria-invalid="!!error || undefined"
        :aria-describedby="error || hint ? `${inputId}-help` : undefined"
        @input="onInput"
        @focus="onFocus"
        @blur="focused = false"
        @click="toEnd"
      >
      <span v-for="i in length" :key="i" class="pin-cell" :data-active="(focused && i - 1 === active) || undefined" aria-hidden="true">
        <span v-if="digits[i - 1] && masked" class="pin-dot" />
        <template v-else>{{ digits[i - 1] }}</template>
      </span>
    </div>
    <p v-if="error" :id="`${inputId}-help`" class="field-error">{{ error }}</p>
    <p v-else-if="hint" :id="`${inputId}-help`" class="field-help">{{ hint }}</p>
  </div>
</template>

<script setup lang="ts">
import { PIN_LENGTH, pinDigits } from '../../utils/secret'

const props = withDefaults(defineProps<{
  id?: string
  label?: string
  // El nombre accesible cuando no lleva etiqueta a la vista (la nombra el selector de `UiSecretInput`).
  ariaLabel?: string
  modelValue?: string
  length?: number
  masked?: boolean
  ok?: boolean
  disabled?: boolean
  error?: string
  hint?: string
  autocomplete?: string
}>(), {
  modelValue: '',
  length: PIN_LENGTH,
  masked: true,
})

const emit = defineEmits<{ 'update:modelValue': [value: string], 'complete': [value: string] }>()

const autoId = useId()
const inputId = computed(() => props.id ?? autoId)
const input = ref<HTMLInputElement | null>(null)
const focused = ref(false)

const digits = computed(() => pinDigits(props.modelValue, props.length))
// La casilla que toca: la siguiente vacía o, con el PIN completo, la última.
const active = computed(() => Math.min(digits.value.length, props.length - 1))

function onInput(event: Event) {
  const el = event.target as HTMLInputElement
  const clean = pinDigits(el.value, props.length)
  // Lo que no es un dígito (una letra, los espacios de un PIN pegado) no se queda en el campo, ni lo que pasa de su
  // largo. Sin `maxlength`: cortaría un PIN pegado con espacios («246 810») antes de quitárselos.
  if (el.value !== clean) el.value = clean
  emit('update:modelValue', clean)
  if (clean.length === props.length) emit('complete', clean)
}

// Siempre se escribe al final: el cursor no se ve, y tocar una casilla del medio no debe partir el PIN.
function toEnd() {
  const el = input.value
  if (el) requestAnimationFrame(() => el.setSelectionRange(el.value.length, el.value.length))
}

function onFocus() {
  focused.value = true
  toEnd()
}

defineExpose({ focus: () => input.value?.focus() })
</script>
