// Con la cuenta del adulto, el dispositivo y la cuenta se combinan solos (useCuenta.sincronizar): al abrir la app, al
// volver a ella y un momento después de cada cambio de un perfil (lo editado, lo terminado, dónde iba). Al abrirla se
// comprueba antes que la sesión guardada siga ahí; y si Supabase Auth la cierra por su cuenta (no pudo renovarla: el
// PIN se cambió en otro dispositivo, o la cuenta ya no existe), la app la olvida y los perfiles se quedan en el
// dispositivo.
export default defineNuxtPlugin(() => {
  const { cuenta, comprobar, olvidar, sincronizar } = useCuenta()
  const cambios = useState<number>('hogar-cambios', () => 0)
  let espera: ReturnType<typeof setTimeout> | undefined

  function programar(ms: number) {
    clearTimeout(espera)
    espera = setTimeout(() => {
      if (cuenta.value) void sincronizar()
    }, ms)
  }

  watch(cambios, () => programar(1500))
  void comprobar().then(() => {
    if (cuenta.value) programar(0)
  })
  useSupabaseClient().auth.onAuthStateChange((evento) => {
    if (evento === 'SIGNED_OUT' && cuenta.value) olvidar()
  })
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible' && cuenta.value) programar(0)
  })
})
