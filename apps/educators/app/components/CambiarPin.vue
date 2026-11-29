<template>
  <!-- Cambiar la clave en dos pasos (0019, 0021). Primero confirma que es él con la actual (entra otra vez con ella,
       `UiSecretInput`); después elige la nueva, un PIN o una contraseña, y la repite (`UiSecretCreate`: el PIN, en las
       mismas casillas). Si no la recuerda, «Olvidé Mi PIN» está en su perfil. -->
  <UiDialog :open="open" :title="t('clave.cambiar')" split @update:open="(v) => { if (!v) emit('close') }">
    <form :id="formId" ref="form" novalidate @submit.prevent="paso === 'actual' ? confirmar() : guardar()">
      <p class="eyebrow">{{ t('pin.paso', { n: paso === 'actual' ? 1 : 2 }) }}</p>
      <template v-if="paso === 'actual'">
        <p class="ui-text mt-1">{{ t('clave.pasoActual') }}</p>
        <UiSecretInput
          v-model="actual"
          v-model:kind="tipoActual"
          class="mt-5"
          autocomplete="current-password"
          :error="error === 'pin_actual' ? (tipoActual === 'pin' ? t('pin.errorActual') : t('clave.errorActual')) : undefined"
        />
      </template>
      <template v-else>
        <p class="ui-text mt-1">{{ t('clave.pasoNueva') }}</p>
        <!-- El rechazo de Auth al guardarla va en su campo -->
        <UiSecretCreate
          ref="campo"
          v-model="nueva"
          v-model:kind="tipoNueva"
          class="mt-5"
          :error="error === 'pin_invalido' ? (nuevaEsPin ? t('kit.pinInvalid') : t('kit.passwordInvalid')) : undefined"
        />
      </template>
      <UiAlert v-if="error === 'espera'" tone="warning" class="mt-5">{{ t('entrar.errorEspera') }}</UiAlert>
      <UiAlert v-else-if="error === 'red'" tone="warning" class="mt-5">{{ t('pin.errorRed') }}</UiAlert>
    </form>

    <template #actions>
      <UiButton tone="neutral" @click="paso === 'actual' ? emit('close') : atras()">
        {{ paso === 'actual' ? t('kit.cancel') : t('pin.atras') }}
      </UiButton>
      <UiButton type="submit" :form="formId" :loading="enviando">
        {{ paso === 'actual' ? t('pin.continuar') : nuevaEsPin ? t('pin.guardar') : t('clave.guardar') }}
      </UiButton>
    </template>
  </UiDialog>
</template>

<script setup lang="ts">
import type { SecretKind } from '@playhub/ui/app/utils/secret'
import type { ErrorPin } from '~/composables/useSesion'

const props = defineProps<{ open: boolean }>()
const emit = defineEmits<{ close: [] }>()

const { t } = useT()
const { toast } = useToast()
const { verificarClave, cambiarClave } = useSesion()

const formId = useId()
const form = ref<HTMLFormElement | null>(null)
const paso = ref<'actual' | 'nueva'>('actual')
// La actual, en lo último que usó en el dispositivo; la nueva empieza igual y puede elegir la otra.
const tipoActual = useSecretKind('pin')
const tipoNueva = ref<SecretKind>(tipoActual.value)
const nuevaEsPin = computed(() => tipoNueva.value === 'pin')
const actual = ref('')
// La nueva ya confirmada (escrita dos veces, `UiSecretCreate`); vacía mientras no lo esté.
const nueva = ref('')
const campo = ref<{ check: () => boolean } | null>(null)
const error = ref<ErrorPin | null>(null)
const enviando = ref(false)

// El campo del paso, listo para escribir.
function enfocar() {
  nextTick(() => form.value?.querySelector('input')?.focus())
}

watch(() => props.open, (abierto) => {
  if (!abierto) return
  paso.value = 'actual'
  tipoNueva.value = tipoActual.value
  actual.value = nueva.value = ''
  error.value = null
  enfocar()
})

// Al cambiar de PIN a contraseña (o al revés) lo escrito se borra, y con ello su aviso.
watch([tipoActual, tipoNueva], () => { error.value = null })
// Al elegir otra clave nueva, el rechazo de la anterior se va.
watch(nueva, () => { if (error.value === 'pin_invalido') error.value = null })

async function confirmar() {
  enviando.value = true
  error.value = await verificarClave(actual.value)
  enviando.value = false
  if (error.value) {
    if (error.value === 'pin_actual') actual.value = ''
    return enfocar()
  }
  // La nueva se elige desde el principio.
  nueva.value = ''
  paso.value = 'nueva'
  enfocar()
}

async function guardar() {
  error.value = null
  // La nueva tiene que estar elegida y repetida: si no, su campo dice qué falta.
  if (!campo.value?.check()) return
  enviando.value = true
  error.value = await cambiarClave(actual.value, nueva.value, tipoNueva.value)
  enviando.value = false
  // Si la actual ya no vale (la cambió en otro dispositivo), vuelve a pedirla.
  if (error.value === 'pin_actual') {
    paso.value = 'actual'
    actual.value = ''
    return enfocar()
  }
  if (error.value) return
  emit('close')
  toast.success(nuevaEsPin.value ? t('pin.cambiado') : t('clave.cambiada'))
}

function atras() {
  paso.value = 'actual'
  nueva.value = ''
  error.value = null
  enfocar()
}
</script>
