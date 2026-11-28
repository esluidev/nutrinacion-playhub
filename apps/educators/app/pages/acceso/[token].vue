<template>
  <!-- La invitación de una organización (0019): dice quién invita y a qué correo. Sin cuenta todavía, pide elegir el
       PIN: con eso nace la cuenta y entra. Con cuenta (por otra organización, o porque también entra a Admin), pide
       entrar y la acepta; si ya está dentro con ese correo, solo aceptar. Vale una vez y vence a los 7 días. -->
  <p v-if="estado === 'cargando'" class="ui-text">{{ t('acceso.cargando') }}</p>

  <UiEmptyState v-else-if="estado === 'no_vale'" icon="warning" :title="t('acceso.noValeTitulo')" :text="t('acceso.noValeTexto')">
    <UiButton variant="outline" @click="navigateTo('/entrar')">{{ t('acceso.irAEntrar') }}</UiButton>
  </UiEmptyState>

  <div v-else-if="info">
    <h1 class="ui-title">{{ t('acceso.titulo', { org: info.organizacion }) }}</h1>
    <p class="ui-text mt-1">{{ modo === 'nueva' ? t('acceso.textoNueva') : modo === 'entrar' ? t('acceso.textoEntrar') : t('acceso.textoDentro') }}</p>
    <form class="mt-6 space-y-5" novalidate @submit.prevent="aceptar">
      <!-- El correo ya va en la invitación: se muestra, no se escribe -->
      <div>
        <p class="field-label">{{ t('acceso.correo') }}</p>
        <p class="field">{{ info.correo }}</p>
      </div>
      <template v-if="modo === 'nueva'">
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
      <UiInput
        v-else-if="modo === 'entrar'"
        v-model="pin"
        :label="conContrasena ? t('entrar.contrasena') : t('entrar.pin')"
        type="password"
        :inputmode="conContrasena ? 'text' : 'numeric'"
        autocomplete="current-password"
        :error="error === 'pin' ? (conContrasena ? t('entrar.errorContrasena') : t('entrar.errorPin')) : undefined"
      />
      <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <UiButton type="submit" block :loading="guardando">{{ modo === 'nueva' ? t('acceso.botonNueva') : t('acceso.boton') }}</UiButton>
    </form>
    <div v-if="modo === 'entrar'" class="mt-5 grid grid-cols-2 gap-3">
      <UiButton variant="outline" to="/pin">{{ t('entrar.olvide') }}</UiButton>
      <UiButton variant="outline" @click="cambiarCampo">{{ conContrasena ? t('entrar.usarPin') : t('entrar.usarContrasena') }}</UiButton>
    </div>
  </div>

  <UiAlert v-else tone="warning">{{ t('entrar.errorRed') }}</UiAlert>
</template>

<script setup lang="ts">
import type { InfoAcceso, ResultadoAcceso } from '~/composables/useSesion'

definePageMeta({ layout: 'entrar' })

const { t } = useT()
const route = useRoute()
const { infoAcceso, correoDeLaSesion, aceptarConPin, aceptarEntrando } = useSesion()

const enlace = String(route.params.token ?? '')
const estado = ref<'cargando' | 'listo' | 'no_vale' | 'red'>('cargando')
const info = ref<InfoAcceso | null>(null)
// Qué pide la página: elegir el PIN (sin cuenta), entrar (con cuenta) o nada (ya está dentro con ese correo).
const modo = ref<'nueva' | 'entrar' | 'dentro'>('nueva')
const conContrasena = ref(false)
const pin = ref('')
const repetido = ref('')
const error = ref<ResultadoAcceso | null>(null)
const guardando = ref(false)

const aviso = computed(() => {
  switch (error.value) {
    case 'credenciales': return { tono: 'danger' as const, texto: conContrasena.value ? t('acceso.errorContrasena') : t('acceso.errorPin') }
    case 'espera': return { tono: 'warning' as const, texto: t('entrar.errorEspera') }
    case 'red': return { tono: 'warning' as const, texto: t('entrar.errorRed') }
    default: return null
  }
})

onMounted(async () => {
  const r = await infoAcceso(enlace)
  if (r === 'no_vale' || r === 'red') {
    estado.value = r
    return
  }
  info.value = r
  if (r.tieneCuenta) modo.value = (await correoDeLaSesion()) === r.correo ? 'dentro' : 'entrar'
  estado.value = 'listo'
})

function cambiarCampo() {
  conContrasena.value = !conContrasena.value
  pin.value = ''
  error.value = null
}

async function aceptar() {
  if (!info.value) return
  guardando.value = true
  const resultado = modo.value === 'nueva'
    ? await aceptarConPin(enlace, info.value.correo, pin.value, repetido.value)
    : await aceptarEntrando(enlace, info.value.correo, modo.value === 'entrar' ? pin.value : null, conContrasena.value)
  guardando.value = false
  if (resultado === 'dentro') return navigateTo('/')
  if (resultado === 'no_vale') {
    estado.value = 'no_vale'
    return
  }
  // La cuenta se creó mientras tanto (otra invitación): ahora toca entrar.
  if (resultado === 'tiene_cuenta') {
    modo.value = 'entrar'
    pin.value = repetido.value = ''
    error.value = null
    return
  }
  if (resultado !== 'no_coinciden' && resultado !== 'red') pin.value = repetido.value = ''
  error.value = resultado
}

useHead({ title: computed(() => (estado.value === 'no_vale' ? t('acceso.noValeTitulo') : t('acceso.cabecera'))) })
</script>
