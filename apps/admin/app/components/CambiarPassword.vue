<template>
  <!-- Cambiar la clave de la cuenta en dos pasos, como en Educators. Primero confirma que es él con la actual (Supabase
       Auth la comprueba, `UiSecretInput`) y después elige la nueva y la repite (`UiSecretCreate`: el PIN se repite en
       las mismas casillas). La clave es una sola y puede ser una contraseña o un PIN de 6 dígitos: el selector dice
       cuál se escribe en cada paso. Si no recuerda la actual, «Olvidé Mi Contraseña» está en su perfil. -->
  <UiDialog :open="open" :title="t('perfil.pwTitle')" split @update:open="(v) => { if (!v) emit('close') }">
    <form :id="formId" ref="form" novalidate @submit.prevent="paso === 'actual' ? confirmar() : guardar()">
      <p class="eyebrow">{{ t('perfil.pwStep', { n: paso === 'actual' ? 1 : 2 }) }}</p>
      <template v-if="paso === 'actual'">
        <p class="ui-text mt-1">{{ t('perfil.pwStepCurrent') }}</p>
        <UiSecretInput
          v-model="actual"
          v-model:kind="tipoActual"
          class="mt-5"
          autocomplete="current-password"
          :error="errorActual"
        />
      </template>
      <template v-else>
        <p class="ui-text mt-1">{{ t('perfil.pwStepNew') }}</p>
        <UiSecretCreate ref="campo" v-model="nueva" v-model:kind="tipo" class="mt-5" :error="errorNueva" />
      </template>
    </form>

    <template #actions>
      <UiButton tone="neutral" @click="paso === 'actual' ? emit('close') : atras()">
        {{ paso === 'actual' ? t('common.cancel') : t('perfil.pwBack') }}
      </UiButton>
      <UiButton type="submit" :form="formId" :loading="enviando" :disabled="paso === 'actual' && !actual">
        {{ paso === 'actual' ? t('perfil.pwContinue') : conPin ? t('secret.savePin') : t('secret.save') }}
      </UiButton>
    </template>
  </UiDialog>
</template>

<script setup lang="ts">
import type { SecretKind } from '@playhub/ui/app/utils/secret'

const props = defineProps<{ open: boolean }>()
const emit = defineEmits<{ close: [] }>()

const { t } = useT()
const { toast } = useToast()
const demo = !isSupabaseConfigured()

const formId = useId()
const form = ref<HTMLFormElement | null>(null)
const paso = ref<'actual' | 'nueva'>('actual')
// La actual, en lo último que se usó en el dispositivo (su selector es el de la entrada); la nueva empieza igual y se
// puede elegir la otra. El dispositivo recuerda el tipo de la nueva cuando ya se guardó, no al tocar su selector.
const tipoActual = useSecretKind('password')
const actual = ref('')
const errorActual = ref('')
// La nueva ya confirmada (escrita dos veces); vacía mientras no lo esté.
const tipo = ref<SecretKind>(tipoActual.value)
const conPin = computed(() => tipo.value === 'pin')
const nueva = ref('')
const campo = ref<{ check: () => boolean } | null>(null)
// El rechazo de Supabase Auth al guardarla («debe ser distinta de la actual»), en su campo.
const errorNueva = ref('')
const enviando = ref(false)

// El campo del paso, listo para escribir.
function enfocar() {
  nextTick(() => form.value?.querySelector('input')?.focus())
}

// La nueva empieza de cero, en el tipo de la actual. `UiSecretCreate` nace limpio cada vez que se llega a su paso.
function reiniciarNueva() {
  tipo.value = tipoActual.value
  nueva.value = errorNueva.value = ''
}

// La actual no vale: se borra y se vuelve a pedir, con el aviso de su tipo.
function pedirActual() {
  paso.value = 'actual'
  actual.value = ''
  errorActual.value = tipoActual.value === 'pin' ? t('perfil.pinWrong') : t('perfil.pwWrong')
  enfocar()
}

watch(() => props.open, (abierto) => {
  if (!abierto) return
  paso.value = 'actual'
  actual.value = errorActual.value = ''
  reiniciarNueva()
  enfocar()
})

// Al cambiar de contraseña a PIN (o al revés) lo escrito se borra, y con ello su aviso.
watch(tipoActual, () => { errorActual.value = '' })
// Al escribir otra clave nueva o cambiar su tipo, el rechazo anterior ya no aplica.
watch([nueva, tipo], () => { errorNueva.value = '' })

async function confirmar() {
  errorActual.value = ''
  if (!demo) {
    enviando.value = true
    const { error } = await useAuth().verificarPassword(actual.value)
    enviando.value = false
    if (error === 'actual') return pedirActual()
    if (error) return toast.error(error)
  }
  reiniciarNueva()
  paso.value = 'nueva'
  enfocar()
}

// El rechazo de Auth, con el texto de su tipo: la misma que ya tenía, una que no llega al mínimo o su mensaje.
function rechazar(error: string) {
  if (error === 'igual') errorNueva.value = conPin.value ? t('secret.samePin') : t('secret.same')
  else if (error === 'invalida') errorNueva.value = conPin.value ? t('secret.pinInvalid') : t('secret.passwordInvalid')
  else errorNueva.value = error
}

async function guardar() {
  errorNueva.value = ''
  // La nueva, elegida y repetida; si no, su campo enseña qué falta.
  if (!campo.value?.check()) return
  if (!demo) {
    enviando.value = true
    const { error } = await useAuth().cambiarPassword(actual.value, nueva.value)
    enviando.value = false
    // Si la actual ya no vale (la cambió en otra sesión), vuelve a pedirla.
    if (error === 'actual') return pedirActual()
    if (error) return rechazar(error)
  }
  // Ya guardada, la entrada de este dispositivo abre en su tipo.
  tipoActual.value = tipo.value
  emit('close')
  toast.success(conPin.value ? t('secret.savedPin') : t('secret.saved'))
}

function atras() {
  paso.value = 'actual'
  reiniciarNueva()
  enfocar()
}
</script>
