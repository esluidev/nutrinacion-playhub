<template>
  <!-- Pedir el enlace de la cuenta: para crearla o para elegir otra clave (`?para=clave`: la olvidó o la cambia desde su
       cuenta; `?para=otro`: el enlace anterior ya no valía). Una sola cosa por pantalla: el correo y, enviado, «Revisa
       tu correo». La clave se elige al abrir el enlace (`/cuenta/clave`), no aquí: sin códigos que copiar (Luis,
       2026-11-28). El enlace vale 15 minutos y una vez. -->
  <div class="ui-panel ui-panel-body mx-auto my-auto w-full max-w-md">
    <template v-if="enviado">
      <UiSymbol icon="mail" tone="sky" />
      <h1 class="ui-title mt-4">{{ t('cuenta.revisa') }}</h1>
      <p class="ui-text mt-1">{{ t('cuenta.enviadoA', { correo: limpio }) }}</p>
      <UiAlert v-if="aviso" class="mt-5" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <div class="mt-6 flex gap-3">
        <UiButton variant="outline" class="flex-1" :to="salida">{{ t('cuenta.volver') }}</UiButton>
        <!-- Entre dos enlaces pasa un minuto: el botón lo cuenta -->
        <UiButton variant="outline" class="flex-1" :loading="ocupado" :disabled="espera > 0" @click="enviar">
          {{ espera > 0 ? t('cuenta.reenviarEn', { n: espera }) : t('cuenta.reenviar') }}
        </UiButton>
      </div>
    </template>

    <form v-else novalidate @submit.prevent="enviar">
      <h1 class="ui-title">{{ titulo }}</h1>
      <p class="ui-text mt-1">{{ t('cuenta.enlaceTexto') }}</p>
      <div class="mt-6 space-y-5">
        <UiInput
          v-model="correo"
          :label="t('cuenta.correo')"
          type="email"
          inputmode="email"
          autocomplete="email"
          :disabled="Boolean(cuenta)"
        />
        <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
        <div class="flex gap-3 pt-5">
          <UiButton type="button" variant="outline" class="flex-1" :to="salida">{{ t('perfil.cancelar') }}</UiButton>
          <UiButton type="submit" class="flex-1" :loading="ocupado">{{ t('cuenta.enviarEnlace') }}</UiButton>
        </div>
      </div>
    </form>
  </div>
</template>

<script setup lang="ts">
import type { ErrorDeCuenta } from '~/composables/useCuenta'

definePageMeta({ layout: 'familia' })

const { t } = useT()
const { toast } = useToast()
const { cuenta, pedirEnlace, comprobar } = useCuenta()
const route = useRoute()
const para = computed(() => String(route.query.para ?? ''))
const tipo = useSecretKind('pin')

const correo = ref(cuenta.value?.correo ?? '')
const limpio = computed(() => correo.value.trim().toLowerCase())
const enviado = ref(false)
const ocupado = ref(false)
const error = ref<ErrorDeCuenta | null>(null)
const aviso = computed(() => avisoDeCuenta(error.value, t, tipo.value))
// Con la cuenta abierta o viniendo de «Olvidé Mi PIN», se vuelve a la cuenta; al crearla, a quién juega.
const yaDentro = Boolean(cuenta.value)
const salida = computed(() => (cuenta.value || para.value ? '/cuenta' : '/'))

const titulo = computed(() => {
  if (enviado.value) return t('cuenta.revisa')
  if (para.value === 'otro') return t('cuenta.pedirOtro')
  if (para.value === 'clave') return tipo.value === 'pin' ? t('cuenta.nuevoPin') : t('cuenta.nuevaContrasena')
  return t('cuenta.crearTitulo')
})
useHead({ title: () => titulo.value })

// Entre dos enlaces pasa un minuto (lo exige la función): el botón lo cuenta, para no pedir uno que no va a salir.
const { left: espera, start: contar } = useCountdown(60)

async function enviar() {
  ocupado.value = true
  error.value = await pedirEnlace(correo.value)
  ocupado.value = false
  if (error.value) return
  if (enviado.value) toast.success(t('cuenta.reenviado'))
  enviado.value = true
  contar()
}

// El enlace se abre en otra pestaña: si ahí ya eligió su clave y entró, al volver a esta ya está dentro.
useAlVolver(async () => {
  if (!enviado.value || yaDentro) return
  await comprobar()
  if (cuenta.value) await navigateTo('/')
})
</script>
