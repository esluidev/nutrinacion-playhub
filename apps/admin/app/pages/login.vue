<template>
  <!-- La misma entrada que Player y Educators (UiAuthShell, DESIGN.md «Entrada»): el correo y la clave de la cuenta, que
       es una sola para Admin, Educators y la app del hogar y puede ser una contraseña o un PIN de 6 dígitos (DESIGN.md
       «Clave»). `UiSecretInput` lleva el selector y el campo de cada una; Admin abre en contraseña y recuerda lo último
       que se usó en el dispositivo. Si se olvida, el botón de abajo (/recuperar) manda un enlace al correo. -->
  <div>
    <h1 class="ui-title">{{ t('auth.login.title') }}</h1>
    <p class="ui-text mt-1">{{ t('auth.login.subtitle') }}</p>

    <form class="mt-6 space-y-5" novalidate @submit.prevent="handleLogin">
      <UiInput id="email" v-model="email" type="email" autocomplete="email" :label="t('auth.login.email')" />
      <UiSecretInput id="password" v-model="password" v-model:kind="tipo" autocomplete="current-password" />

      <UiAlert v-if="error" tone="danger">{{ error }}</UiAlert>

      <!-- La única acción principal de la vista: lima, y con aire antes para que el formulario respire -->
      <div class="pt-3">
        <UiButton type="submit" block :loading="isLoading">{{ t('auth.login.submit') }}</UiButton>
      </div>
    </form>
    <UiButton class="mt-5" variant="outline" block to="/recuperar">{{ conPin ? t('auth.login.forgotPin') : t('auth.login.forgot') }}</UiButton>
  </div>
</template>

<script setup lang="ts">
definePageMeta({ layout: 'auth' })

const { t } = useT()
useHead({ title: computed(() => `${t('auth.login.submit')} · Admin`) })
const email = ref('')
const password = ref('')
const tipo = useSecretKind('password')
const conPin = computed(() => tipo.value === 'pin')
const isLoading = ref(false)
const error = ref('')

// Al cambiar de contraseña a PIN (o al revés) lo escrito se borra, y con ello su aviso.
watch(tipo, () => { error.value = '' })

async function handleLogin() {
  error.value = ''
  if (!isSupabaseConfigured()) {
    navigateTo('/organizacion')
    return
  }
  if (!email.value.trim() || !password.value) {
    error.value = conPin.value ? t('auth.login.missingPin') : t('auth.login.missing')
    return
  }

  isLoading.value = true
  const { error: authError } = await useAuth().signIn(email.value.trim(), password.value)
  isLoading.value = false

  if (authError) {
    if (authError.code === 'invalid_credentials') {
      error.value = conPin.value ? t('auth.login.invalidPin') : t('auth.login.invalid')
      // Las casillas del PIN quedan listas para escribirlo otra vez; la contraseña se corrige sobre lo escrito.
      if (conPin.value) password.value = ''
    }
    else {
      error.value = authError.message
    }
    return
  }
  // El aterrizaje lo decide la superficie de acceso (superadmin → Platform; admin o
  // colaborador → su organización), no una ruta fija.
  navigateTo(useContexto().rutaInicial())
}
</script>
