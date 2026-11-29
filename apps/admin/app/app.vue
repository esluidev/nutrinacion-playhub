<template>
  <NuxtLayout>
    <NuxtPage />
  </NuxtLayout>

  <!-- Avisos de acciones, globales: una sola instancia para toda la app. -->
  <UiToaster :region-label="t('common.notifications')" />
</template>

<script setup lang="ts">
const { t } = useT()

// Los textos propios del UI Kit salen del i18n de Admin (español e inglés).
provideUiLabels(() => ({
  cancel: t('common.cancel'),
  close: t('common.close'),
  loading: t('table.loading'),
  empty: t('table.empty'),
  emptyFiltered: t('table.emptyFiltered'),
  search: t('table.searchPh'),
  all: t('common.all'),
  optional: `(${t('common.optional')})`,
  pin: t('secret.pin'),
  password: t('secret.password'),
  secretKind: t('secret.kind'),
  showSecret: t('secret.show'),
  hideSecret: t('secret.hide'),
  // Elegir una clave nueva (`UiSecretCreate`)
  pinNew: t('secret.pinNew'),
  pinRepeat: t('secret.pinRepeat'),
  pinReady: t('secret.pinReady'),
  pinInvalid: t('secret.pinInvalid'),
  pinRepeatMissing: t('secret.pinRepeatMissing'),
  pinMismatch: t('secret.pinMismatch'),
  passwordHint: t('secret.passwordHint'),
  passwordRepeat: t('secret.passwordRepeat'),
  passwordInvalid: t('secret.passwordInvalid'),
  passwordMismatch: t('secret.passwordMismatch'),
  showing: (desde, hasta, total) => t('table.showing', { desde, hasta, total }),
}))

// La versión nueva de la app instalada: el aviso con «Actualizar».
useActualizacionApp(() => ({ mensaje: t('instalar.version'), accion: t('instalar.actualizar') }))

onMounted(() => {
  if (isSupabaseConfigured()) {
    const { fetchUser } = useAuth()
    fetchUser()
  }
})
</script>
