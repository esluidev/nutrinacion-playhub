// Sesión de la gestión de Player: solo el superadmin (el equipo de Nutrinación) entra a
// construir, probar y publicar el contenido. Usa Supabase Auth con las mismas cuentas que
// Admin; un usuario sin `superadmin` no pasa de la entrada. El runner no pide sesión.

import { isAuthRetryableFetchError } from '@supabase/supabase-js'

export interface UsuarioPlayer {
  nombre: string
  email: string
}

// Una sola comprobación a la vez: dos navegaciones seguidas esperan la misma, y ninguna pasa por «sin usuario»
// mientras la otra todavía pregunta.
let comprobando: Promise<void> | null = null

export function useSesion() {
  const usuario = useState<UsuarioPlayer | null>('player-usuario', () => null)
  const cargada = useState('player-sesion-cargada', () => false)
  // La base no respondió: no se sabe si la cuenta es superadmin. No es lo mismo que no serlo.
  const sinComprobar = useState('player-sesion-sin-comprobar', () => false)

  // Lee la sesión guardada y comprueba en la base que sea superadmin. Si no se pudo preguntar (un corte de red), la
  // sesión se queda como está y se vuelve a comprobar en la siguiente navegación: cerrarla ahí sacaba a quien sí es
  // superadmin. A quien no lo es se le cierra solo la sesión de Player en este navegador, no la de Admin ni la de sus
  // otros dispositivos (`signOut` sin `scope` las cierra todas).
  async function comprobar() {
    usuario.value = null
    sinComprobar.value = false
    if (!isSupabaseConfigured()) {
      cargada.value = true
      return
    }

    const supabase = useSupabaseClient()
    const { data: { user }, error: errorDeSesion } = await supabase.auth.getUser()
    if (!user) {
      // Sin sesión guardada, o con una que ya no vale: queda fuera. Si Auth no respondió, no se sabe.
      if (isAuthRetryableFetchError(errorDeSesion)) sinComprobar.value = true
      else cargada.value = true
      return
    }

    const { data: perfil, error } = await supabase
      .from('perfiles')
      .select('nombre, apellido, email, superadmin')
      .eq('usuario_id', user.id)
      .maybeSingle()

    if (error) {
      sinComprobar.value = true
      return
    }
    cargada.value = true
    if (!perfil?.superadmin) {
      await supabase.auth.signOut({ scope: 'local' })
      return
    }
    usuario.value = {
      nombre: [perfil.nombre, perfil.apellido].filter(Boolean).join(' ') || (perfil.email ?? user.email ?? ''),
      email: perfil.email ?? user.email ?? '',
    }
  }

  async function cargar() {
    if (cargada.value) return
    comprobando ??= comprobar().finally(() => { comprobando = null })
    await comprobando
  }

  /** Devuelve el error para mostrar, o null si entró. */
  async function entrar(email: string, password: string): Promise<string | null> {
    if (!isSupabaseConfigured()) {
      return 'Player no tiene Supabase configurado (NUXT_PUBLIC_SUPABASE_URL y NUXT_PUBLIC_SUPABASE_ANON_KEY).'
    }
    const { error } = await useSupabaseClient().auth.signInWithPassword({ email: email.trim(), password })
    if (error) return 'El correo o la contraseña no son correctos.'
    cargada.value = false
    await cargar()
    if (usuario.value) return null
    return sinComprobar.value
      ? 'No se pudo comprobar tu cuenta. Inténtalo de nuevo.'
      : 'Player es solo para el equipo de Nutrinación (superadmin).'
  }

  // Cierra la sesión de Player en este navegador; la de Admin sigue abierta.
  async function salir() {
    if (isSupabaseConfigured()) await useSupabaseClient().auth.signOut({ scope: 'local' })
    usuario.value = null
    await navigateTo('/entrar')
  }

  return { usuario, sinComprobar, cargar, entrar, salir }
}
