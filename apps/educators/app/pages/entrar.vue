<template>
  <!-- Entrar con el correo y la clave de la cuenta (0019), que es una sola y puede ser un PIN de 6 dígitos (como nace
       la de un educador) o una contraseña (quien también entra a Admin: es la misma cuenta). `UiSecretInput` lleva el
       selector y el campo de cada una; Educators abre en PIN y recuerda lo último que se usó en el dispositivo. Si se
       olvida, el botón de abajo (/pin) manda un enlace al correo para elegir otra. -->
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
      <UiSecretInput
        v-model="pin"
        v-model:kind="tipo"
        autocomplete="current-password"
        :error="error === 'pin' ? (conContrasena ? t('entrar.errorContrasena') : t('entrar.errorPin')) : undefined"
      />
      <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <!-- Con aire antes de la acción principal: el formulario respira -->
      <div class="pt-3">
        <UiButton type="submit" block :loading="cargando">{{ t('entrar.boton') }}</UiButton>
      </div>
    </form>
    <UiButton class="mt-5" variant="outline" block to="/pin">{{ conContrasena ? t('entrar.olvideContrasena') : t('entrar.olvide') }}</UiButton>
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
const tipo = useSecretKind('pin')
const conContrasena = computed(() => tipo.value === 'password')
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

// Al cambiar de PIN a contraseña (o al revés) lo escrito se borra, y con ello su aviso.
watch(tipo, () => { error.value = null })

async function enviar() {
  cargando.value = true
  const resultado = await entrar(correo.value, pin.value, tipo.value)
  cargando.value = false
  if (resultado === 'dentro') return navigateTo('/')
  if (resultado !== 'correo' && resultado !== 'red') pin.value = ''
  error.value = resultado
}

useHead({ title: computed(() => t('entrar.boton')) })
</script>
