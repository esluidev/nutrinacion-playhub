<template>
  <UiBadge :tone="TONOS_TALLER[estado]" dot>{{ t(`estado.${estado}`) }}</UiBadge>
</template>

<script setup lang="ts">
import { TONOS_TALLER } from '~/utils/talleres'
import type { EstadoTaller } from '~/utils/talleres'

// El mismo estado se ve igual en Admin y Educators (UI_SESSION_TONES): hoy en sol, próximo en
// cielo, sin completar y cancelado en coral, completado en lima.
defineProps<{ estado: EstadoTaller }>()
const { t } = useT()
</script>
