// Si Supabase Auth cierra la sesión por su cuenta (no pudo renovarla: el PIN se cambió en otro dispositivo, o la
// cuenta ya no existe), Educators vuelve a «Entrar» en vez de seguir pidiendo datos sin sesión.
export default defineNuxtPlugin(() => {
  // El token de la sesión propia de antes de 0019 ya no sirve para nada: se quita del dispositivo.
  try { localStorage.removeItem('playhub-educadores-token') }
  catch { /* sin almacenamiento */ }
  const { dentro, demo, olvidar } = useSesion()
  if (demo) return
  useSupabaseClient().auth.onAuthStateChange((evento) => {
    if (evento !== 'SIGNED_OUT' || !dentro.value) return
    olvidar()
    void navigateTo('/entrar')
  })
})
