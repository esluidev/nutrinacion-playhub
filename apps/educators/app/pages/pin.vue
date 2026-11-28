<template>
  <!-- «Olvidé Mi PIN» (0019), en dos pasos, como en la app del hogar: el correo, y después el código de 6 dígitos que
       llega a él y el PIN nuevo. Con el código, Supabase Auth abre la sesión y se guarda el PIN: queda dentro. -->
  <div>
    <h1 class="ui-title">{{ t('olvide.titulo') }}</h1>
    <p class="ui-text mt-1">{{ paso === 'correo' ? t('olvide.texto') : t('olvide.enviadoA', { correo: correo.trim().toLowerCase() }) }}</p>
    <form class="mt-6 space-y-5" novalidate @submit.prevent="paso === 'correo' ? enviarCodigo() : guardar()">
      <UiInput
        v-if="paso === 'correo'"
        v-model="correo"
        :label="t('entrar.correo')"
        type="email"
        inputmode="email"
        autocomplete="email"
        :error="error === 'correo' ? t('entrar.errorCorreo') : undefined"
      />
      <template v-else>
        <UiInput
          v-model="codigo"
          :label="t('olvide.codigo')"
          inputmode="numeric"
          autocomplete="one-time-code"
          :error="error === 'codigo' ? t('olvide.errorCodigo') : undefined"
        />
        <UiInput
          v-model="pin"
          :label="t('pin.nuevo')"
          type="password"
          inputmode="numeric"
          autocomplete="new-password"
          :hint="t('pin.ayuda')"
          :error="error === 'pin_invalido' ? t('pin.errorInvalido') : undefined"
        />
        <UiInput
          v-model="repetido"
          :label="t('pin.repetir')"
          type="password"
          inputmode="numeric"
          autocomplete="new-password"
          :error="error === 'no_coinciden' ? t('pin.errorNoCoinciden') : undefined"
        />
      </template>
      <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <UiButton type="submit" block :loading="ocupado">{{ paso === 'correo' ? t('olvide.enviar') : t('olvide.guardar') }}</UiButton>
    </form>
    <div class="mt-5 grid grid-cols-2 gap-3">
      <UiButton variant="outline" :to="dentro ? '/cuenta' : '/entrar'">{{ t('kit.cancel') }}</UiButton>
      <UiButton v-if="paso === 'codigo'" variant="outline" :loading="reenviando" :disabled="espera > 0" @click="reenviar">
        {{ espera > 0 ? t('olvide.reenviarEn', { n: espera }) : t('olvide.reenviar') }}
      </UiButton>
    </div>
  </div>
</template>

<script setup lang="ts">
import type { ErrorCodigo } from '~/composables/useSesion'

definePageMeta({ layout: 'entrar' })

const { t, locale } = useT()
const { toast } = useToast()
const { dentro, educador, pedirCodigo, confirmarCodigo } = useSesion()

const paso = ref<'correo' | 'codigo'>('correo')
const correo = ref(educador.value?.correo ?? '')
const codigo = ref('')
const pin = ref('')
const repetido = ref('')
const error = ref<ErrorCodigo | null>(null)
const ocupado = ref(false)
const reenviando = ref(false)

// Entre dos códigos pasa un minuto: el botón lo cuenta, para no pedir uno que no va a salir.
const espera = ref(0)
let reloj: ReturnType<typeof setInterval> | undefined
function contar() {
  espera.value = 60
  clearInterval(reloj)
  reloj = setInterval(() => {
    espera.value -= 1
    if (espera.value <= 0) clearInterval(reloj)
  }, 1000)
}
onBeforeUnmount(() => clearInterval(reloj))

const aviso = computed(() => {
  switch (error.value) {
    case 'sin_acceso': return { tono: 'warning' as const, texto: t('entrar.errorSinAcceso') }
    case 'envio': return { tono: 'warning' as const, texto: t('olvide.errorEnvio') }
    case 'espera': return { tono: 'warning' as const, texto: t('entrar.errorEspera') }
    case 'red': return { tono: 'warning' as const, texto: t('entrar.errorRed') }
    default: return null
  }
})

async function enviarCodigo() {
  ocupado.value = true
  error.value = await pedirCodigo(correo.value, locale.value)
  ocupado.value = false
  if (error.value) return
  paso.value = 'codigo'
  contar()
}

async function reenviar() {
  reenviando.value = true
  error.value = await pedirCodigo(correo.value, locale.value)
  reenviando.value = false
  if (error.value) return
  contar()
  toast.success(t('olvide.reenviado'))
}

async function guardar() {
  ocupado.value = true
  error.value = await confirmarCodigo(correo.value, codigo.value, pin.value, repetido.value)
  ocupado.value = false
  if (error.value) {
    if (error.value === 'codigo') codigo.value = ''
    return
  }
  toast.success(t('pin.cambiado'))
  await navigateTo('/')
}

useHead({ title: computed(() => t('olvide.titulo')) })
</script>
