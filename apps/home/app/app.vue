<template>
  <NuxtLayout>
    <NuxtPage />
  </NuxtLayout>
  <UiToaster />
</template>

<script setup lang="ts">
const { t, locale } = useT()

// Los textos propios del UI Kit salen del i18n de la app (español e inglés).
provideUiLabels(() => ({
  cancel: t('kit.cancel'),
  close: t('kit.close'),
  loading: t('kit.loading'),
  optional: t('kit.optional'),
  search: t('kit.search'),
  select: t('kit.select'),
  retry: t('kit.retry'),
  runner: t('kit.runner'),
  runnerFailed: t('kit.runnerFailed'),
  runnerFailedText: t('kit.runnerFailedText'),
  pin: t('kit.pin'),
  password: t('kit.password'),
  secretKind: t('kit.secretKind'),
  showSecret: t('kit.showSecret'),
  hideSecret: t('kit.hideSecret'),
  pinNew: t('kit.pinNew'),
  pinRepeat: t('kit.pinRepeat'),
  pinReady: t('kit.pinReady'),
  pinInvalid: t('kit.pinInvalid'),
  pinRepeatMissing: t('kit.pinRepeatMissing'),
  pinMismatch: t('kit.pinMismatch'),
  passwordHint: t('kit.passwordHint'),
  passwordRepeat: t('kit.passwordRepeat'),
  passwordInvalid: t('kit.passwordInvalid'),
  passwordMismatch: t('kit.passwordMismatch'),
}))

// La versión nueva de la app instalada: el aviso con «Actualizar», nunca mientras se juega.
useActualizacionApp(() => ({ mensaje: t('kit.updateReady'), accion: t('kit.update') }), ruta => ruta.startsWith('/jugar'))

useHead({ htmlAttrs: { lang: locale }, titleTemplate: title => (title ? `${title} · ${t('app.name')}` : t('app.name')) })
</script>
