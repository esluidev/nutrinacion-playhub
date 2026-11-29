import type { AuthUser, InvitacionInfo, Organizacion, Perfil } from '~/utils/types'

// Los rechazos de Supabase Auth al guardar una clave: `igual` (la que ya tenía), `invalida` (no llega al mínimo) o, si
// es otra cosa, su mensaje. El texto lo pone la vista, según sea PIN o contraseña.
function errorDeClave(error: { code?: string, message: string }): string {
  if (error.code === 'same_password') return 'igual'
  if (error.code === 'weak_password') return 'invalida'
  return error.message
}

export function useAuth() {
  const user = useState<AuthUser | null>('auth-user', () => null)
  const loading = useState('auth-loading', () => true)
  // El enlace de la clave vale una vez: canjeado, si guardar la clave falla, el reintento usa la sesión que ya abrió.
  const enlaceCanjeado = useState<string | null>('auth-enlace-canjeado', () => null)

  // Resuelve la sesion actual → perfil + contexto (organizaciones que administro o donde colaboro).
  // Un usuario de Auth sin perfil = registro incompleto: no se considera autenticado.
  async function fetchUser() {
    if (!isSupabaseConfigured()) {
      loading.value = false
      return
    }

    const supabase = useSupabaseClient()

    try {
      const { data: { user: authUser }, error } = await supabase.auth.getUser()

      if (error || !authUser) {
        user.value = null
        return
      }

      const { data: perfil } = await supabase
        .from('perfiles')
        .select('*')
        .eq('usuario_id', authUser.id)
        .maybeSingle<Perfil>()

      if (!perfil) {
        user.value = null
        return
      }

      // Idioma de UI = idioma del perfil (es/en).
      useLocale().value = perfil.idioma === 'en' ? 'en' : 'es'

      // Superficie de acceso: las organizaciones que administro y aquellas donde soy colaborador
      // activo, cada una por su tabla de pertenencia (decisión 011). La organización viene
      // embebida porque el switcher la nombra. El superadmin no tiene acceso por serlo: debajo
      // de Platform solo ve lo suyo (la RLS lo filtra igual).
      const [{ data: adminRows }, { data: colabRows }] = await Promise.all([
        supabase.from('organizacion_administradores').select('titular, organizaciones(*)').eq('perfil_id', perfil.id),
        supabase.from('organizacion_colaboradores').select('organizaciones(*)').eq('perfil_id', perfil.id).eq('activo', true),
      ])

      const admin = ((adminRows as { titular: boolean, organizaciones: Organizacion }[] | null) ?? [])
        .filter(r => r.organizaciones)
      const colabora = ((colabRows as { organizaciones: Organizacion }[] | null) ?? [])
        .filter(r => r.organizaciones)

      user.value = {
        id: authUser.id,
        email: authUser.email!,
        perfil,
        organizaciones: admin.map(r => r.organizaciones),
        colaboraEn: colabora.map(r => r.organizaciones),
        titularDe: admin.filter(r => r.titular).map(r => r.organizaciones.id),
      }
    }
    catch {
      user.value = null
    }
    finally {
      loading.value = false
    }
  }

  async function signIn(email: string, password: string) {
    const supabase = useSupabaseClient()
    const { data, error } = await supabase.auth.signInWithPassword({ email, password })

    if (!error && data.user) {
      await fetchUser()
    }

    return { data, error }
  }

  // Solo en este navegador (`scope: 'local'`). La misma cuenta puede estar abierta en Educators, en la app del hogar o
  // en otro dispositivo (0019, 0020): sin `scope`, Supabase las cierra todas, también la de la tableta a mitad de un
  // taller.
  async function signOut() {
    const supabase = useSupabaseClient()
    await supabase.auth.signOut({ scope: 'local' })
    user.value = null
    navigateTo('/login')
  }

  // Valida un token de invitacion (Edge Function con service role: el RLS impide leer
  // `invitaciones` a un visitante anonimo).
  async function validateInvitation(token: string): Promise<{ info: InvitacionInfo | null, error: string | null }> {
    const supabase = useSupabaseClient()
    const { data, error } = await supabase.functions.invoke('canjear-invitacion', {
      body: { action: 'validar', token },
    })

    if (error) return { info: null, error: 'No se pudo validar la invitacion. Intenta de nuevo.' }
    if (!data?.ok) return { info: null, error: data?.error || 'La invitacion no es valida.' }
    return { info: data.invitacion as InvitacionInfo, error: null }
  }

  // Canjea la invitacion: la Edge Function crea la cuenta de Auth + el perfil y enlaza a la
  // organizacion (como administrador o colaborador); luego iniciamos sesion con las credenciales
  // recien definidas.
  async function redeemInvitation(payload: {
    token: string
    email: string
    password: string
    nombre: string
    apellido: string
  }): Promise<{ error: string | null }> {
    const supabase = useSupabaseClient()
    const { data, error } = await supabase.functions.invoke('canjear-invitacion', {
      body: { action: 'canjear', ...payload },
    })

    if (error) return { error: 'No se pudo completar el registro. Intenta de nuevo.' }
    if (!data?.ok) return { error: data?.error || 'No se pudo completar el registro.' }

    const { error: signInError } = await signIn(payload.email, payload.password)
    return { error: signInError ? signInError.message : null }
  }

  // ── Mi cuenta ────────────────────────────────────────────────────────────────
  // El perfil propio: la base solo deja cambiar nombre, apellido, avatar, idioma y los teléfonos
  // (grant por columna).
  async function actualizarPerfil(datos: { nombre: string, apellido: string, idioma: 'es' | 'en', telefono_movil: string, telefono_oficina: string }) {
    if (!user.value) return { error: 'Sin sesión' }
    const { error } = await useSupabaseClient().from('perfiles').update({
      nombre: datos.nombre.trim() || null,
      apellido: datos.apellido.trim() || null,
      idioma: datos.idioma,
      telefono_movil: datos.telefono_movil.trim() || null,
      telefono_oficina: datos.telefono_oficina.trim() || null,
    }).eq('id', user.value.perfil.id)
    if (!error) await fetchUser()
    return { error: error?.message ?? null }
  }

  // La clave de la cuenta es una sola para Admin, Educators y la app del hogar, y puede ser una contraseña o un PIN de
  // 6 dígitos (0021): aquí siempre viaja su valor, sea cual sea. Cambiarla va en dos pasos, como en Educators: primero
  // se comprueba la actual entrando con ella (`verificarPassword`) y después se cambia (`cambiarPassword`, que la
  // vuelve a comprobar).
  async function verificarPassword(actual: string): Promise<{ error: 'actual' | string | null }> {
    if (!user.value) return { error: 'Sin sesión' }
    const { error } = await useSupabaseClient().auth.signInWithPassword({ email: user.value.email, password: actual })
    if (!error) return { error: null }
    return { error: error.code === 'invalid_credentials' || error.status === 400 ? 'actual' : error.message }
  }

  // La clave nueva de la sesión abierta.
  async function guardarClave(clave: string): Promise<{ error: 'igual' | 'invalida' | string | null }> {
    const { error } = await useSupabaseClient().auth.updateUser({ password: clave })
    return { error: error ? errorDeClave(error) : null }
  }

  async function cambiarPassword(actual: string, nueva: string): Promise<{ error: 'actual' | 'igual' | 'invalida' | string | null }> {
    const { error: e1 } = await verificarPassword(actual)
    if (e1) return { error: e1 }
    return guardarClave(nueva)
  }

  // «Olvidé mi contraseña» (/recuperar, 0021), igual que en Educators y en la app del hogar: la Edge Function manda al
  // correo un enlace que abre `/clave` de Admin (`app: 'admin'`); un enlace y no un código que se copia (Luis,
  // 2026-11-28). Responde `ok` también si ese correo no tiene cuenta (no dice quién la tiene); `correo` es un correo
  // mal escrito y `envio`, que el correo no salió.
  async function enviarEnlaceClave(correo: string, idioma: string): Promise<{ error: 'correo' | 'envio' | null }> {
    const { data, error } = await useSupabaseClient().functions.invoke('enviar-enlace-clave', {
      body: { correo: correo.trim().toLowerCase(), idioma, app: 'admin' },
    })
    const r = data as { ok?: boolean, error?: string } | null
    if (error || !r) return { error: 'envio' }
    if (r.ok) return { error: null }
    return { error: r.error === 'correo' ? 'correo' : 'envio' }
  }

  // Con el enlace del correo (`token_hash`), Supabase Auth abre la sesión de esa cuenta (sustituye la que hubiera en
  // el navegador). Se canjea al guardar la clave, no al abrir la página, para que la vista previa de un correo o de un
  // chat no lo gaste. Vale una vez: vencido o ya usado es `enlace`; sin conexión, el mensaje de Auth. Uno ya canjeado
  // aquí no se vuelve a canjear: el reintento de guardar sigue con su sesión.
  async function canjearEnlaceClave(tokenHash: string): Promise<{ error: 'enlace' | string | null }> {
    if (!tokenHash) return { error: 'enlace' }
    if (enlaceCanjeado.value === tokenHash) return { error: null }
    const { error } = await useSupabaseClient().auth.verifyOtp({ token_hash: tokenHash, type: 'recovery' })
    if (error) return { error: error.name === 'AuthRetryableFetchError' || error.status === 0 ? error.message : 'enlace' }
    enlaceCanjeado.value = tokenHash
    return { error: null }
  }

  return {
    user, loading, fetchUser, signIn, signOut, validateInvitation, redeemInvitation,
    actualizarPerfil, verificarPassword, cambiarPassword, guardarClave, enviarEnlaceClave, canjearEnlaceClave,
  }
}
