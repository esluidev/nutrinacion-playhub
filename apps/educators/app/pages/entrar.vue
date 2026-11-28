<template>
  <!-- Entrar con correo y PIN (0019): la cuenta del educador. El PIN se elige al aceptar la primera invitación; si se
       olvida, «Olvidé Mi PIN» (/pin) manda un código al correo. Quien también entra a Admin usa su contraseña de
       Admin, que es la misma cuenta: «Usar Contraseña» cambia el campo. -->
  <div>
    <h1 class="ui-title">{{ t('entrar.titulo') }}</h1>
    <p class="ui-text mt-1">{{ t('entrar.texto') }}</p>
    <form class="mt-6 space-y-5" novalidate @submit.prevent="enviar">
      <UiInput
        v-model="correo"
        :label="t('entrar.correo')"
        type="email"
        inputmode="email"
        autocomplete="email"
        :error="error === 'correo' ? t('entrar.errorCorreo') : undefined"
      />
      <UiInput
        v-model="pin"
        :label="conContrasena ? t('entrar.contrasena') : t('entrar.pin')"
        type="password"
        :inputmode="conContrasena ? 'text' : 'numeric'"
        autocomplete="current-password"
        :error="error === 'pin' ? (conContrasena ? t('entrar.errorContrasena') : t('entrar.errorPin')) : undefined"
      />
      <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <UiButton type="submit" block :loading="cargando">{{ t('entrar.boton') }}</UiButton>
    </form>
    <div class="mt-5 grid grid-cols-2 gap-3">
      <UiButton variant="outline" to="/pin">{{ t('entrar.olvide') }}</UiButton>
      <UiButton variant="outline" @click="cambiarCampo">{{ conContrasena ? t('entrar.usarPin') : t('entrar.usarContrasena') }}</UiButton>
    </div>
    <UiAlert v-if="demo" tone="info" class="mt-6">{{ t('entrar.prueba') }}</UiAlert>
  </div>
</template>

<script setup lang="ts">
import type { ResultadoEntrada } from '~/composables/useSesion'

definePageMeta({ layout: 'entrar' })

const { t } = useT()
const { demo, entrar } = useSesion()
const correo = ref('')
const pin = ref('')
const conContrasena = ref(false)
const error = ref<ResultadoEntrada | null>(null)
const cargando = ref(false)

// Lo que no es de un campo va en un aviso: credenciales, una cuenta que no es de un educador, demasiados intentos
// seguidos (el límite de Supabase, que se levanta solo) o sin conexión.
const aviso = computed(() => {
  switch (error.value) {
    case 'credenciales': return { tono: 'danger' as const, texto: conContrasena.value ? t('entrar.errorCredencialesContrasena') : t('entrar.errorCredenciales') }
    case 'sin_acceso': return { tono: 'warning' as const, texto: t('entrar.errorSinAcceso') }
    case 'espera': return { tono: 'warning' as const, texto: t('entrar.errorEspera') }
    case 'red': return { tono: 'warning' as const, texto: t('entrar.errorRed') }
    default: return null
  }
})

function cambiarCampo() {
  conContrasena.value = !conContrasena.value
  pin.value = ''
  error.value = null
}

async function enviar() {
  cargando.value = true
  const resultado = await entrar(correo.value, pin.value, conContrasena.value)
  cargando.value = false
  if (resultado === 'dentro') return navigateTo('/')
  if (resultado !== 'correo' && resultado !== 'red') pin.value = ''
  error.value = resultado
}

useHead({ title: computed(() => t('entrar.boton')) })
</script>
