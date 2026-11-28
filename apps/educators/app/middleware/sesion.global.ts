// Todo Educators pide sesión de educador, salvo la entrada, la invitación (`/acceso/<token>`, 0019) y «Olvidé mi PIN»
// (`/pin`), que se abren con o sin sesión. Al cargar la app se comprueba la sesión guardada (educador_sesion): si ya no
// vale, se olvida y se vuelve a «Entrar».
export default defineNuxtRouteMiddleware(async (to) => {
  const { dentro, comprobar } = useSesion()
  await comprobar()
  if (to.path.startsWith('/acceso/') || to.path === '/pin') return
  if (to.path === '/entrar') {
    if (dentro.value) return navigateTo('/')
    return
  }
  if (!dentro.value) return navigateTo('/entrar')
})
