<template>
  <!-- El estado del taller (tarea 030), como la modalidad: tres opciones a la vista que se marcan en cielo y, debajo, qué
       significa la elegida. Se guarda con el único botón del pie («Guardar» al crear, «Guardar Cambios» en el detalle):
       publicado lo pide todo; borrador y revisión, solo el storyboard. Un taller publicado y sin empezar puede volver a
       borrador o a revisión (0030): entonces avisa de que sus educadores dejan de verlo. -->
  <div>
    <div class="grid grid-cols-3 gap-3 sm:max-w-lg">
      <button
        v-for="estado in ESTADOS"
        :key="estado"
        type="button"
        data-tone="sky"
        class="select-card items-start justify-start px-4 py-3 pr-10 text-left text-body font-extrabold text-ink"
        :aria-pressed="state.estado === estado"
        @click="state.estado = estado"
      >
        <span class="selected-mark"><UiIcon name="check" /></span>
        {{ t(`wizard.state.${estado}`) }}
      </button>
    </div>
    <p class="ui-caption mt-2">{{ t(`wizard.stateDesc.${state.estado}`) }}</p>
    <p v-if="publicado && state.estado !== 'PUBLICADO'" class="ui-caption mt-1 font-bold text-ink">{{ t('wizard.stateUnpublish') }}</p>
  </div>
</template>

<script setup lang="ts">
import type { WizardEstado } from '~/composables/useWorkshopWizard'

// `publicado`: el taller guardado ya está publicado (en el detalle).
defineProps<{ publicado?: boolean }>()

const ESTADOS: WizardEstado[] = ['BORRADOR', 'EN_REVISION', 'PUBLICADO']

const { t } = useT()
const { state } = useWorkshopWizard()
</script>
