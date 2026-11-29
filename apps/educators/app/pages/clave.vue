<template>
  <!-- Lo que abre el enlace del correo de «Olvidé Mi PIN» (`?token_hash=`), igual que en la app del hogar: elegir la
       clave nueva, un PIN o una contraseña, y repetirla (`UiSecretCreate`: el PIN se repite en las mismas casillas). El
       enlace confirma que el correo es suyo; se canjea al guardar, no al abrir la página, para que la vista previa de
       un correo o de un chat no lo gaste. Vale 15 minutos y una vez. Se abre con o sin sesión (el middleware la deja
       pasar), también en un navegador donde nunca entró: al guardar queda dentro. -->
  <div>
    <template v-if="vencido">
      <UiSymbol icon="alert" tone="sun" />
      <h1 class="ui-title mt-4">{{ t('clave.enlaceVencido') }}</h1>
      <UiButton class="mt-6" block to="/pin">{{ t('clave.pedirOtro') }}</UiButton>
    </template>

    <form v-else novalidate @submit.prevent="guardar">
      <h1 class="ui-title">{{ titulo }}</h1>
      <div class="mt-6 space-y-5">
        <UiSecretCreate
          ref="campo"
          v-model="clave"
          v-model:kind="tipo"
          :error="error === 'pin_invalido' ? (conPin ? t('kit.pinInvalid') : t('kit.passwordInvalid')) : undefined"
        />
        <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
        <div class="pt-5">
          <UiButton type="submit" block :loading="ocupado">{{ t('clave.guardarYEntrar') }}</UiButton>
        </div>
      </div>
    </form>
  </div>
</template>

<script setup lang="ts">
import type { SecretKind } from '@playhub/ui/app/utils/secret'
import type { ErrorEnlace } from '~/composables/useSesion'

definePageMeta({ layout: 'entrar' })

const { t } = useT()
const { toast } = useToast()
const { guardarClaveConEnlace } = useSesion()
const token = String(useRoute().query.token_hash ?? '')

// La clave ya confirmada (escrita dos veces); vacía mientras no lo esté.
const clave = ref('')
const campo = ref<{ check: () => boolean } | null>(null)
// Empieza en lo último que se usó en este dispositivo (PIN en Educators); se puede elegir la otra.
const tipo = ref<SecretKind>(useSecretKind('pin').value)
const conPin = computed(() => tipo.value === 'pin')

// Sin enlace, o con uno vencido o ya usado, solo queda pedir otro.
const vencido = ref(!token)
const error = ref<ErrorEnlace | null>(null)
const ocupado = ref(false)

const titulo = computed(() => {
  if (vencido.value) return t('clave.enlaceVencido')
  return conPin.value ? t('clave.eligePin') : t('clave.eligeContrasena')
})
useHead({ title: titulo })

// Lo que no es de la clave va en un aviso: una cuenta que no es de un educador, demasiados intentos seguidos (el
// límite de Supabase, que se levanta solo) o sin conexión.
const aviso = computed(() => {
  switch (error.value) {
    case 'sin_acceso': return { tono: 'warning' as const, texto: t('entrar.errorSinAcceso') }
    case 'espera': return { tono: 'warning' as const, texto: t('entrar.errorEspera') }
    case 'red': return { tono: 'warning' as const, texto: t('entrar.errorRed') }
    default: return null
  }
})

// Al cambiar de PIN a contraseña (o al revés), o al elegir otra clave, el aviso de la anterior se va.
watch([tipo, clave], () => { error.value = null })

async function guardar() {
  error.value = null
  // La clave tiene que estar elegida y repetida: si no, su campo dice qué falta.
  if (!campo.value?.check()) return
  ocupado.value = true
  error.value = await guardarClaveConEnlace(token, clave.value, tipo.value)
  ocupado.value = false
  if (error.value) {
    if (error.value === 'enlace') vencido.value = true
    return
  }
  toast.success(conPin.value ? t('pin.cambiado') : t('clave.cambiada'))
  await navigateTo('/')
}
</script>
