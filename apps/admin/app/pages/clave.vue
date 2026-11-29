<template>
  <!-- Lo que abre el enlace del correo (`?token_hash=`), igual que en la app del hogar: elegir la clave de la cuenta,
       una contraseña o un PIN, y repetirla (`UiSecretCreate`: el PIN se repite en las mismas casillas). El enlace
       confirma que el correo es suyo y se canjea al guardar, no al abrir la página, para que la vista previa de un
       correo o de un chat no lo gaste; vale 15 minutos y una vez. Con él, Supabase Auth abre la sesión de esa cuenta
       y se guarda la clave: queda dentro. -->
  <div>
    <template v-if="vencido">
      <UiSymbol icon="alert" tone="sun" />
      <h1 class="ui-title mt-4">{{ t('auth.recover.expired') }}</h1>
      <UiButton class="mt-6" block to="/recuperar">{{ t('auth.recover.askAnother') }}</UiButton>
    </template>

    <form v-else novalidate @submit.prevent="guardar">
      <h1 class="ui-title">{{ titulo }}</h1>
      <div class="mt-6 space-y-5">
        <UiSecretCreate ref="campo" v-model="clave" v-model:kind="tipo" :error="errorClave" />
        <UiAlert v-if="aviso" tone="warning">{{ aviso }}</UiAlert>
        <div class="pt-5">
          <!-- La única acción principal de la vista: lima -->
          <UiButton type="submit" block :loading="ocupado">{{ t('auth.recover.saveAndEnter') }}</UiButton>
        </div>
      </div>
    </form>
  </div>
</template>

<script setup lang="ts">
import type { SecretKind } from '@playhub/ui/app/utils/secret'

definePageMeta({ layout: 'auth' })

const { t } = useT()
const { toast } = useToast()
const { fetchUser, canjearEnlaceClave, guardarClave } = useAuth()
const { rutaInicial } = useContexto()
const demo = !isSupabaseConfigured()
const token = String(useRoute().query.token_hash ?? '')

// La clave ya confirmada (escrita dos veces); vacía mientras no lo esté.
const clave = ref('')
const campo = ref<{ check: () => boolean } | null>(null)
// Empieza en lo último que se usó en este dispositivo (contraseña en Admin); se puede elegir la otra. El dispositivo
// recuerda la elegida cuando ya se guardó, no al tocar el selector.
const delDispositivo = useSecretKind('password')
const tipo = ref<SecretKind>(delDispositivo.value)
const conPin = computed(() => tipo.value === 'pin')
const titulo = computed(() => (conPin.value ? t('auth.recover.chooseTitlePin') : t('auth.recover.chooseTitle')))
useHead({ title: computed(() => `${titulo.value} · Admin`) })

const vencido = ref(!token)
// El rechazo de Auth a la clave va en su campo; lo demás (sin conexión), en el aviso.
const errorClave = ref('')
const aviso = ref('')
const ocupado = ref(false)
// Al escribir otra clave o cambiar de tipo, el rechazo anterior ya no aplica.
watch([clave, tipo], () => { errorClave.value = aviso.value = '' })

async function guardar() {
  errorClave.value = aviso.value = ''
  if (!campo.value?.check()) return
  if (demo) return navigateTo('/login')

  ocupado.value = true
  const { error: errorEnlace } = await canjearEnlaceClave(token)
  if (errorEnlace) {
    ocupado.value = false
    if (errorEnlace === 'enlace') vencido.value = true
    else aviso.value = errorEnlace
    return
  }
  // Ya está dentro con esa cuenta, aunque la clave nueva aún no se haya guardado.
  const { error } = await guardarClave(clave.value)
  // Elegir la misma que ya tenía no es un error: sigue siendo su clave.
  if (error && error !== 'igual') {
    ocupado.value = false
    if (error === 'invalida') errorClave.value = conPin.value ? t('secret.pinInvalid') : t('secret.passwordInvalid')
    else aviso.value = error
    return
  }
  await fetchUser()
  delDispositivo.value = tipo.value
  toast.success(conPin.value ? t('secret.savedPin') : t('secret.saved'))
  await navigateTo(rutaInicial())
}
</script>
