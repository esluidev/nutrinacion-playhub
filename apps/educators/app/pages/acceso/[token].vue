<template>
  <!-- La invitación de una organización (0019): dice quién invita y a qué correo. Sin cuenta todavía, pide elegir la
       clave (un PIN de 6 dígitos o una contraseña) y repetirla, con `UiSecretCreate`: con eso nace la cuenta y entra.
       Con cuenta (por otra organización, o porque también entra a Admin o a la app del hogar), pide entrar
       (`UiSecretInput`) y la acepta; si ya está dentro con ese correo, solo aceptar. Vale una vez y vence a los 7
       días. -->
  <p v-if="estado === 'cargando'" class="ui-text">{{ t('acceso.cargando') }}</p>

  <UiEmptyState v-else-if="estado === 'no_vale'" icon="warning" :title="t('acceso.noValeTitulo')" :text="t('acceso.noValeTexto')">
    <UiButton variant="outline" @click="navigateTo('/entrar')">{{ t('acceso.irAEntrar') }}</UiButton>
  </UiEmptyState>

  <div v-else-if="info">
    <h1 class="ui-title">{{ t('acceso.titulo', { org: info.organizacion }) }}</h1>
    <p class="ui-text mt-1">{{ subtitulo }}</p>
    <form class="mt-6 space-y-5" novalidate @submit.prevent="aceptar">
      <!-- El correo ya va en la invitación: se muestra, no se escribe -->
      <div>
        <p class="field-label">{{ t('acceso.correo') }}</p>
        <p class="field">{{ info.correo }}</p>
      </div>
      <UiSecretCreate
        v-if="modo === 'nueva'"
        ref="campo"
        v-model="nueva"
        v-model:kind="tipoNueva"
        :error="error === 'pin_invalido' ? (esPin ? t('kit.pinInvalid') : t('kit.passwordInvalid')) : undefined"
      />
      <UiSecretInput
        v-else-if="modo === 'entrar'"
        v-model="clave"
        v-model:kind="tipoEntrar"
        autocomplete="current-password"
        :error="error === 'pin' ? (esPin ? t('entrar.errorPin') : t('entrar.errorContrasena')) : undefined"
      />
      <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
      <!-- Con aire antes de la acción principal: el formulario respira -->
      <div class="pt-3">
        <UiButton type="submit" block :loading="guardando">{{ boton }}</UiButton>
      </div>
    </form>
    <UiButton v-if="modo === 'entrar'" class="mt-5" variant="outline" block to="/pin">{{ esPin ? t('entrar.olvide') : t('entrar.olvideContrasena') }}</UiButton>
  </div>

  <UiAlert v-else tone="warning">{{ t('entrar.errorRed') }}</UiAlert>
</template>

<script setup lang="ts">
import type { SecretKind } from '@playhub/ui/app/utils/secret'
import type { InfoAcceso, ResultadoAcceso } from '~/composables/useSesion'

definePageMeta({ layout: 'entrar' })

const { t } = useT()
const route = useRoute()
const { infoAcceso, correoDeLaSesion, aceptarNueva, aceptarEntrando } = useSesion()

const enlace = String(route.params.token ?? '')
const estado = ref<'cargando' | 'listo' | 'no_vale' | 'red'>('cargando')
const info = ref<InfoAcceso | null>(null)
// Qué pide la página: elegir la clave (sin cuenta), entrar (con cuenta) o nada (ya está dentro con ese correo).
const modo = ref<'nueva' | 'entrar' | 'dentro'>('nueva')
// Al elegirla, empieza en PIN (lo de un educador); al entrar, en lo último que se usó en el dispositivo.
const tipoNueva = ref<SecretKind>('pin')
const tipoEntrar = useSecretKind('pin')
const esPin = computed(() => (modo.value === 'nueva' ? tipoNueva.value : tipoEntrar.value) === 'pin')
// La clave nueva ya confirmada (escrita dos veces, `UiSecretCreate`); vacía mientras no lo esté.
const nueva = ref('')
const campo = ref<{ check: () => boolean } | null>(null)
// La clave con la que entra quien ya tiene cuenta.
const clave = ref('')
const error = ref<ResultadoAcceso | null>(null)
const guardando = ref(false)

const subtitulo = computed(() => {
  if (modo.value === 'entrar') return t('acceso.textoEntrar')
  if (modo.value === 'dentro') return t('acceso.textoDentro')
  return esPin.value ? t('acceso.textoNueva') : t('acceso.textoNuevaContrasena')
})
const boton = computed(() => {
  if (modo.value !== 'nueva') return t('acceso.boton')
  return esPin.value ? t('acceso.botonNueva') : t('acceso.botonNuevaContrasena')
})
const aviso = computed(() => {
  switch (error.value) {
    case 'credenciales': return { tono: 'danger' as const, texto: esPin.value ? t('acceso.errorPin') : t('acceso.errorContrasena') }
    case 'espera': return { tono: 'warning' as const, texto: t('entrar.errorEspera') }
    case 'red': return { tono: 'warning' as const, texto: t('entrar.errorRed') }
    default: return null
  }
})

// Al cambiar de PIN a contraseña (o al revés) lo escrito se borra, y con ello su aviso; también al elegir otra clave.
watch([tipoNueva, tipoEntrar, nueva], () => { error.value = null })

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

async function aceptar() {
  if (!info.value) return
  error.value = null
  // La clave nueva tiene que estar elegida y repetida: si no, su campo dice qué falta.
  if (modo.value === 'nueva' && !campo.value?.check()) return
  guardando.value = true
  const resultado = modo.value === 'nueva'
    ? await aceptarNueva(enlace, info.value.correo, nueva.value, tipoNueva.value)
    : await aceptarEntrando(enlace, info.value.correo, modo.value === 'entrar' ? clave.value : null, tipoEntrar.value)
  guardando.value = false
  if (resultado === 'dentro') return navigateTo('/')
  if (resultado === 'no_vale') {
    estado.value = 'no_vale'
    return
  }
  // La cuenta se creó mientras tanto (otra invitación): ahora toca entrar.
  if (resultado === 'tiene_cuenta') {
    modo.value = 'entrar'
    clave.value = ''
    error.value = null
    return
  }
  // Al entrar, una clave que no valió se borra; la nueva se queda elegida para volver a intentarlo.
  if (resultado !== 'red') clave.value = ''
  error.value = resultado
}

useHead({ title: computed(() => (estado.value === 'no_vale' ? t('acceso.noValeTitulo') : t('acceso.cabecera'))) })
</script>
