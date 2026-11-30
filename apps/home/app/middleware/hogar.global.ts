// El orden de la primera vez (tarea 025): el país, después el primer perfil (o entrar con la cuenta, que los trae); y
// para jugar, alguien que juegue. Ajustes siempre se puede abrir.
// Unirse a un taller (`/code`) no pide nada: se puede entrar con un QR sin haber configurado la app. Tampoco el
// enlace del correo (`/cuenta/clave`): puede abrirse en un navegador donde la app nunca se usó, y lleva su token.
// Mientras la app solo sirve para unirse a talleres (`soloTalleres`), todo lleva a escribir el código.
export default defineNuxtRouteMiddleware((to) => {
  if (import.meta.server) return
  if (useRuntimeConfig().public.soloTalleres) {
    const destino = destinoSoloTalleres(to.path)
    return destino ? navigateTo(destino, { replace: true }) : undefined
  }
  if (to.path === '/ajustes' || to.path === '/code' || to.path.startsWith('/code/') || to.path === '/cuenta/clave') return
  const { pais, perfiles, actual } = useHogar()
  if (!pais.value) return to.path === '/pais' ? undefined : navigateTo('/pais')
  const sinPerfil = ['/perfiles/nuevo', '/pais', '/cuenta']
  if (!perfiles.value.length) return sinPerfil.some(ruta => to.path.startsWith(ruta)) ? undefined : navigateTo('/perfiles/nuevo')
  const conPerfil = ['/inicio', '/explorar', '/unidades', '/jugar']
  if (conPerfil.some(ruta => to.path.startsWith(ruta)) && !actual.value) return navigateTo('/')
})
