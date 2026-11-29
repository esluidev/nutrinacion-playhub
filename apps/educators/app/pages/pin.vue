<template>
  <!-- «Olvidé Mi PIN» / «Olvidé Mi Contraseña» (0021): pedir el enlace para elegir otra clave, igual que en la app del
       hogar. Una sola cosa por pantalla: el correo y, enviado, «Revisa tu correo». La clave se elige al abrir el enlace
       (`/clave`), no aquí: sin códigos que copiar (Luis, 2026-11-28). El enlace vale 15 minutos y una vez. -->
  <div>
    <template v-if="enviado">
      <UiSymbol icon="mail" tone="sky" />
      <h1 class="ui-title mt-4">{{ t('olvide.revisa') }}</h1>
      <p class="ui-text mt-1">{{ t('olvide.enviadoA', { correo: limpio }) }}</p>
      <UiAlert v-if="aviso" class="mt-5" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <div class="mt-6 flex gap-3">
        <UiButton variant="outline" class="flex-1" :to="salida">{{ t('olvide.volver') }}</UiButton>
        <!-- Entre dos enlaces pasa un minuto: el botón lo cuenta -->
        <UiButton variant="outline" class="flex-1" :loading="ocupado" :disabled="espera > 0" @click="enviar">
          {{ espera > 0 ? t('olvide.reenviarEn', { n: espera }) : t('olvide.reenviar') }}
        </UiButton>
      </div>
    </template>

    <form v-else novalidate @submit.prevent="enviar">
      <h1 class="ui-title">{{ titulo }}</h1>
      <p class="ui-text mt-1">{{ t('olvide.texto') }}</p>
      <div class="mt-6 space-y-5">
        <!-- Con la sesión abierta, el enlace es para su cuenta: el correo llega puesto -->
        <UiInput
          v-model="correo"
          :label="t('entrar.correo')"
          type="email"
          inputmode="email"
          autocomplete="email"
          :disabled="Boolean(educador)"
          :error="error === 'correo' ? t('entrar.errorCorreo') : undefined"
        />
        <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
        <div class="flex gap-3 pt-5">
          <UiButton type="button" variant="outline" class="flex-1" :to="salida">{{ t('kit.cancel') }}</UiButton>
          <UiButton type="submit" class="flex-1" :loading="ocupado">{{ t('olvide.enviar') }}</UiButton>
        </div>
      </div>
    </form>
  </div>
</template>

<script setup lang="ts">
import type { ErrorEnlace } from '~/composables/useSesion'

definePageMeta({ layout: 'entrar' })

const { t } = useT()
const { toast } = useToast()
const { dentro, educador, pedirEnlace, comprobar } = useSesion()
// Lo último con que entró en este dispositivo: lo nombró el botón que trajo aquí, y lo sigue el título.
const tipo = useSecretKind('pin')

const correo = ref(educador.value?.correo ?? '')
const limpio = computed(() => correo.value.trim().toLowerCase())
const enviado = ref(false)
const ocupado = ref(false)
const error = ref<ErrorEnlace | null>(null)
// Con la sesión abierta se vino desde el perfil, y ahí se vuelve; sin ella, a «Entrar».
const yaDentro = dentro.value
const salida = computed(() => (dentro.value ? '/cuenta' : '/entrar'))

const titulo = computed(() => {
  if (enviado.value) return t('olvide.revisa')
  return tipo.value === 'pin' ? t('olvide.titulo') : t('olvide.tituloContrasena')
})
useHead({ title: titulo })

// Lo que no es del campo del correo va en un aviso.
const aviso = computed(() => {
  switch (error.value) {
    case 'envio': return { tono: 'warning' as const, texto: t('olvide.errorEnvio') }
    case 'red': return { tono: 'warning' as const, texto: t('entrar.errorRed') }
    default: return null
  }
})

// Entre dos enlaces pasa un minuto: el botón lo cuenta, para no pedir uno que no va a salir.
const { left: espera, start: contar } = useCountdown(60)

async function enviar() {
  ocupado.value = true
  error.value = await pedirEnlace(correo.value)
  ocupado.value = false
  if (error.value) return
  if (enviado.value) toast.success(t('olvide.reenviado'))
  enviado.value = true
  contar()
}

// El enlace se abre en otra pestaña: si ahí ya eligió su clave y entró, al volver a esta ya está dentro.
useAlVolver(async () => {
  if (!enviado.value || yaDentro) return
  await comprobar()
  if (dentro.value) await navigateTo('/')
})
</script>
