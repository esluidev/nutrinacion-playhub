<template>
  <!-- La portada de un storyboard (`storyboards.portada`), que Player sirve desde la `portada.svg` de su carpeta, con
       la caja y el recorte que le da quien la pone (sus clases van a la imagen). Sin portada, o si no carga, lo que
       venga dentro en su lugar: el símbolo en el tono de su área. -->
  <img v-if="src && !fallo" v-bind="$attrs" :src="src" alt="" decoding="async" @error="fallo = true">
  <slot v-else />
</template>

<script setup lang="ts">
defineOptions({ inheritAttrs: false })
const props = defineProps<{ portada?: string | null }>()
const player = useUrlDePlayer()
const src = computed(() => (player.value && props.portada ? `${player.value.replace(/\/+$/, '')}/${props.portada}` : null))
const fallo = ref(false)
watch(src, () => { fallo.value = false })
</script>
