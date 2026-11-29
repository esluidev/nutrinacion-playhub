<template>
  <!-- Lo que abre el enlace del correo (`?token_hash=`): elegir la clave de la cuenta, un PIN o una contraseña, y
       repetirla (`UiSecretCreate`: el PIN se repite en las mismas casillas). Sirve para crear la cuenta y para
       elegir otra clave: el enlace confirma que el correo es suyo. El enlace se canjea al guardar, no al abrir la
       página, para que la vista previa de un correo o de un chat no lo gaste; vale 15 minutos y una vez. Se puede
       abrir en un navegador donde la app nunca se usó (el middleware lo deja pasar): la clave queda elegida y con
       ella se entra donde se use la app. -->
  <div class="ui-panel ui-panel-body mx-auto my-auto w-full max-w-md">
    <template v-if="vencido">
      <UiSymbol icon="alert" tone="sun" />
      <h1 class="ui-title mt-4">{{ t('cuenta.enlaceVencido') }}</h1>
      <UiButton class="mt-6" block to="/cuenta/enlace?para=otro">{{ t('cuenta.pedirOtro') }}</UiButton>
    </template>

    <form v-else novalidate @submit.prevent="guardar">
      <h1 class="ui-title">{{ conPin ? t('cuenta.eligePin') : t('cuenta.eligeContrasena') }}</h1>
      <div class="mt-6 space-y-5">
        <UiSecretCreate ref="campo" v-model="clave" v-model:kind="tipo" />
        <UiAlert v-if="aviso" :tone="aviso.tono">{{ aviso.texto }}</UiAlert>
        <div class="pt-5">
          <UiButton type="submit" block :loading="ocupado">{{ t('cuenta.guardarYEntrar') }}</UiButton>
        </div>
      </div>
    </form>

    <PerfilesPorGuardar :perfiles="pendientes" @listo="navigateTo('/')" />
  </div>
</template>

<script setup lang="ts">
import type { SecretKind } from '@playhub/ui/app/utils/secret'
import type { ErrorDeCuenta } from '~/composables/useCuenta'
import type { Perfil } from '~/utils/perfiles'

definePageMeta({ layout: 'familia' })

const { t } = useT()
const { toast } = useToast()
const { cuenta, guardarClave, alEntrar } = useCuenta()
// Con la cuenta ya abierta aquí (cambia su clave): la misma cuenta, nada que combinar.
const yaDentro = Boolean(cuenta.value)
const token = String(useRoute().query.token_hash ?? '')

// La clave ya confirmada (escrita dos veces); vacía mientras no lo esté.
const clave = ref('')
const campo = ref<{ check: () => boolean } | null>(null)
// Empieza en lo último que se usó en este dispositivo (PIN en la app del hogar); se puede elegir la otra.
const tipo = ref<SecretKind>(useSecretKind('pin').value)
const conPin = computed(() => tipo.value === 'pin')
useHead({ title: () => (conPin.value ? t('cuenta.eligePin') : t('cuenta.eligeContrasena')) })

const vencido = ref(!token)
const error = ref<ErrorDeCuenta | null>(null)
const ocupado = ref(false)
const pendientes = ref<Perfil[]>([])
const aviso = computed(() => avisoDeCuenta(error.value, t, tipo.value))
watch(tipo, () => { error.value = null })

async function guardar() {
  error.value = null
  if (!campo.value?.check()) return
  ocupado.value = true
  error.value = await guardarClave(token, clave.value, tipo.value)
  if (error.value) {
    ocupado.value = false
    if (error.value === 'enlace') vencido.value = true
    return
  }
  toast.success(conPin.value ? t('cuenta.pinGuardado') : t('cuenta.contrasenaGuardada'))
  if (yaDentro) {
    await navigateTo('/cuenta')
    return
  }
  // Al crear la cuenta, los perfiles de este dispositivo suben solos; si la cuenta ya tenía otros, se pregunta.
  pendientes.value = await alEntrar()
  ocupado.value = false
  if (!pendientes.value.length) await navigateTo('/')
}
</script>
