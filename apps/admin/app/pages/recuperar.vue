<template>
  <!-- «Olvidé mi contraseña» (0021), igual que en la app del hogar: una sola cosa por pantalla. Aquí, el correo y,
       enviado, «Revisa tu correo». Al correo llega un enlace, no un código que se copia (Luis, 2026-11-28): la clave
       se elige al abrirlo (`/clave`), no aquí. El enlace vale 15 minutos y una vez. Se llega desde la entrada y, con
       sesión, desde el perfil. -->
  <div>
    <template v-if="enviado">
      <UiSymbol icon="mail" tone="sky" />
      <h1 class="ui-title mt-4">{{ t('auth.recover.checkTitle') }}</h1>
      <p class="ui-text mt-1">{{ t('auth.recover.sentTo', { correo: correoLimpio }) }}</p>
      <UiAlert v-if="aviso" class="mt-5" tone="warning">{{ aviso }}</UiAlert>
      <div class="mt-6 flex gap-3">
        <UiButton variant="outline" class="flex-1" :to="salida">{{ t('auth.recover.back') }}</UiButton>
        <!-- Entre dos enlaces pasa un minuto: el botón lo cuenta -->
        <UiButton variant="outline" class="flex-1" :loading="ocupado" :disabled="espera > 0" @click="enviar">
          {{ espera > 0 ? t('auth.recover.resendIn', { n: espera }) : t('auth.recover.resend') }}
        </UiButton>
      </div>
    </template>

    <form v-else novalidate @submit.prevent="enviar">
      <h1 class="ui-title">{{ titulo }}</h1>
      <p class="ui-text mt-1">{{ t('auth.recover.subtitle') }}</p>
      <div class="mt-6 space-y-5">
        <!-- Con sesión (viene del perfil), el enlace va al correo de su cuenta -->
        <UiInput
          v-model="correo"
          type="email"
          inputmode="email"
          autocomplete="email"
          :label="t('auth.login.email')"
          :disabled="yaDentro"
          :error="errorCorreo"
        />
        <UiAlert v-if="aviso" tone="warning">{{ aviso }}</UiAlert>
        <div class="flex gap-3 pt-5">
          <UiButton type="button" variant="outline" class="flex-1" :to="salida">{{ t('common.cancel') }}</UiButton>
          <!-- La única acción principal de la vista: lima -->
          <UiButton type="submit" class="flex-1" :loading="ocupado">{{ t('auth.recover.send') }}</UiButton>
        </div>
      </div>
    </form>
  </div>
</template>

<script setup lang="ts">
definePageMeta({ layout: 'auth' })

const { t, locale } = useT()
const { toast } = useToast()
const { user, fetchUser, enviarEnlaceClave } = useAuth()
const { rutaInicial } = useContexto()
const demo = !isSupabaseConfigured()

// Con sesión (viene del perfil), su correo ya está puesto y se vuelve al perfil; sin ella, a la entrada.
const yaDentro = Boolean(user.value)
const salida = computed(() => (user.value ? '/perfil' : '/login'))
const correo = ref(user.value?.email ?? '')
const correoLimpio = computed(() => correo.value.trim().toLowerCase())
const enviado = ref(false)
const ocupado = ref(false)
const errorCorreo = ref('')
const aviso = ref('')

// El título nombra la clave como lo último que se usó en este dispositivo (contraseña en Admin).
const tipo = useSecretKind('password')
const titulo = computed(() => {
  if (enviado.value) return t('auth.recover.checkTitle')
  return tipo.value === 'pin' ? t('auth.recover.titlePin') : t('auth.recover.title')
})
useHead({ title: computed(() => `${titulo.value} · Admin`) })

// Entre dos enlaces pasa un minuto (lo exige la función): el botón lo cuenta, para no pedir uno que no va a salir.
const { left: espera, start: contar } = useCountdown(60)

// Pide el enlace. No dice si el correo tiene cuenta: la función responde igual.
async function enviar() {
  errorCorreo.value = aviso.value = ''
  if (!correoLimpio.value) {
    errorCorreo.value = t('auth.recover.errorEmail')
    return
  }
  if (!demo) {
    ocupado.value = true
    const { error } = await enviarEnlaceClave(correoLimpio.value, locale.value)
    ocupado.value = false
    if (error === 'correo') errorCorreo.value = t('auth.recover.errorEmail')
    else if (error) aviso.value = t('auth.recover.errorSend')
    if (error) return
  }
  if (enviado.value) toast.success(t('auth.recover.resent'))
  enviado.value = true
  contar()
}

// El enlace se abre en otra pestaña: si ahí ya eligió su clave y entró, al volver a esta ya está dentro.
useAlVolver(async () => {
  if (!enviado.value || yaDentro || demo) return
  await fetchUser()
  if (user.value) await navigateTo(rutaInicial())
})
</script>
