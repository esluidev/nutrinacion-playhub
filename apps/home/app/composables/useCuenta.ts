import { combinar, porGuardar, sinEstos } from '~/utils/cuenta'
import type { PerfilDeCuenta } from '~/utils/cuenta'
import type { Perfil } from '~/utils/perfiles'
import { secretValid } from '@playhub/ui/app/utils/secret'
import type { SecretKind } from '@playhub/ui/app/utils/secret'

// La cuenta del adulto (0020, tarea 025; Luis, 2026-11-27 y 2026-11-28): opcional, una cuenta de Supabase Auth con su
// correo y una sola clave, que puede ser un PIN de 6 dígitos o una contraseña (0021; es la misma cuenta que la de un
// educador o un administrador con ese correo). La crea él mismo: a su correo llega un enlace (`enviar-enlace-hogar`, 15
// minutos; un enlace y no un código que se copia: Luis, 2026-11-28) que abre `/cuenta/clave`, donde elige su clave; el
// enlace confirma que el correo es suyo, y el mismo camino sirve para elegir otra clave. Sin
// bloqueo por intentos: si Supabase Auth limita los intentos seguidos, se avisa de esperar un momento. Con la cuenta,
// los perfiles, lo que terminó cada uno y dónde iba se guardan también en ella y bajan a cada dispositivo donde se
// entre (utils/cuenta.ts). La sesión la guarda el cliente de Supabase; aquí solo se recuerda de quién es, para saberlo
// al abrir la app. Si la sesión deja de valer, se olvida sin más: los perfiles se quedan en el dispositivo.
const CUENTA = 'playhub-hogar-cuenta'

export interface Cuenta { correo: string }

/** Lo que puede salir mal al pedir el enlace, al elegir la clave con él o al entrar. */
export type ErrorDeCuenta = 'correo' | 'espera' | 'envio' | 'enlace' | 'credenciales' | 'intentos' | 'pin_invalido' | 'red'

const SEIS = /^\d{6}$/

function leerCuenta(): Cuenta | null {
  if (!import.meta.client) return null
  try {
    const valor = JSON.parse(localStorage.getItem(CUENTA) ?? 'null')
    return typeof valor?.correo === 'string' ? { correo: valor.correo } : null
  }
  catch { return null }
}

function escribirCuenta(cuenta: Cuenta | null) {
  try {
    if (cuenta) localStorage.setItem(CUENTA, JSON.stringify(cuenta))
    else localStorage.removeItem(CUENTA)
  }
  catch { /* sin almacenamiento: dura lo que dure la página */ }
}

// Sin sesión, las funciones del hogar responden 28000 o, si la petición salió sin cuenta, 42501.
const sesionVencida = (error: { code?: string } | null) => error?.code === '28000' || error?.code === '42501'

/** Por qué Auth no dejó entrar o no aceptó un código: sin conexión, demasiados intentos seguidos o, lo demás, que no son. */
function falloDeAuth(error: { name?: string, status?: number, code?: string }): ErrorDeCuenta {
  if (error.name === 'AuthRetryableFetchError' || error.status === 0) return 'red'
  if (error.status === 429 || error.code === 'over_request_rate_limit') return 'intentos'
  return 'credenciales'
}

export function useCuenta() {
  const cuenta = useState<Cuenta | null>('hogar-cuenta', () => leerCuenta())
  const enCurso = useState<boolean>('hogar-sincronizando', () => false)
  const otraVez = useState<boolean>('hogar-sincronizar-otra-vez', () => false)
  // Mientras se pregunta si los perfiles de este dispositivo se guardan en la cuenta, nada se sube.
  const preguntando = useState<boolean>('hogar-cuenta-preguntando', () => false)
  const { locale } = useT()
  const hogar = useHogar()
  // Con qué se entró la última vez en este dispositivo (PIN o contraseña): lo nombran el selector y los botones.
  const tipoRecordado = useSecretKind('pin')
  // El enlace vale una vez: canjeado, si guardar la clave falla, el reintento usa la sesión que ya abrió.
  const canjeado = useState<string | null>('hogar-enlace-canjeado', () => null)

  function olvidar() {
    cuenta.value = null
    escribirCuenta(null)
  }

  function recordar(correo: string | undefined) {
    cuenta.value = { correo: (correo ?? '').toLowerCase() }
    escribirCuenta(cuenta.value)
  }

  /** Al abrir la app: si la sesión guardada ya no está, se olvida la cuenta; sin conexión, se queda como estaba. */
  async function comprobar(): Promise<void> {
    try {
      const { data, error } = await useSupabaseClient().auth.getSession()
      if (data.session) recordar(data.session.user.email)
      else if (cuenta.value && (!error || falloDeAuth(error) !== 'red')) olvidar()
    }
    catch { /* sin conexión */ }
  }

  /** Manda el enlace al correo: para crear la cuenta o para elegir otra clave. */
  async function pedirEnlace(correo: string): Promise<ErrorDeCuenta | null> {
    const limpio = correo.trim().toLowerCase()
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(limpio)) return 'correo'
    try {
      const { data, error } = await useSupabaseClient().functions.invoke('enviar-enlace-hogar', { body: { correo: limpio, idioma: locale.value } })
      if (error) return 'red'
      return data?.ok ? null : (data?.error as ErrorDeCuenta | undefined) ?? 'envio'
    }
    catch { return 'red' }
  }

  /**
   * Con el enlace del correo (`token`) elige su clave (un PIN o una contraseña, `kind`) y entra: crear la cuenta o
   * elegir otra clave. El enlace confirma el correo y vale una vez; vencido o ya usado es `enlace`. Elegir la misma
   * clave que ya tenía no es un error.
   */
  async function guardarClave(token: string, clave: string, kind: SecretKind = 'pin'): Promise<ErrorDeCuenta | null> {
    if (!token) return 'enlace'
    if (!secretValid(kind, clave)) return 'pin_invalido'
    try {
      const auth = useSupabaseClient().auth
      if (canjeado.value !== token) {
        const { error } = await auth.verifyOtp({ token_hash: token, type: 'recovery' })
        if (error) {
          const fallo = falloDeAuth(error)
          return fallo === 'credenciales' ? 'enlace' : fallo
        }
        canjeado.value = token
      }
      const { data, error: errClave } = await auth.updateUser({ password: clave })
      if (errClave && errClave.code !== 'same_password') return falloDeAuth(errClave) === 'red' ? 'red' : 'envio'
      const correo = data.user?.email ?? (await auth.getUser()).data.user?.email
      tipoRecordado.value = kind
      recordar(correo)
      return null
    }
    catch { return 'red' }
  }

  /** Entra con su correo y su clave: su PIN de 6 dígitos o su contraseña (`kind`, lo que marca el selector). */
  async function entrar(correo: string, clave: string, kind: SecretKind = 'pin'): Promise<ErrorDeCuenta | null> {
    if (!correo.trim() || (kind === 'pin' ? !SEIS.test(clave) : !clave)) return 'credenciales'
    try {
      const { data, error } = await useSupabaseClient().auth.signInWithPassword({ email: correo.trim().toLowerCase(), password: clave })
      if (error) return falloDeAuth(error)
      tipoRecordado.value = kind
      recordar(data.user?.email ?? correo.trim())
      return null
    }
    catch { return 'red' }
  }

  async function bajar(): Promise<PerfilDeCuenta[] | null> {
    if (!cuenta.value) return null
    const { data, error } = await useSupabaseClient().rpc('hogar_perfiles')
    if (sesionVencida(error)) olvidar()
    return error ? null : (data as unknown as PerfilDeCuenta[])
  }

  /**
   * Combina lo del dispositivo con la cuenta: baja lo de la cuenta, sube lo que tiene más nuevo y deja en el
   * dispositivo el resultado. Sin conexión, no pasa nada: se intenta con el siguiente cambio o al volver a la app.
   */
  async function sincronizar(): Promise<void> {
    if (!cuenta.value || preguntando.value) return
    if (enCurso.value) {
      otraVez.value = true
      return
    }
    enCurso.value = true
    try {
      let remoto = await bajar()
      if (!remoto || !cuenta.value) return
      let { datos, subir } = combinar(hogar.datos(), remoto)
      if (subir.length) {
        const { data, error } = await useSupabaseClient().rpc('hogar_guardar_perfiles', { p_perfiles: subir as never })
        if (sesionVencida(error)) olvidar()
        if (error) return
        remoto = data as unknown as PerfilDeCuenta[]
        ;({ datos } = combinar(hogar.datos(), remoto))
      }
      hogar.aplicar(datos)
    }
    catch { /* sin conexión */ }
    finally {
      enCurso.value = false
      if (otraVez.value) {
        otraVez.value = false
        void sincronizar()
      }
    }
  }

  /**
   * Justo después de entrar: los perfiles de este dispositivo que la cuenta no conoce, para preguntar si se guardan en
   * ella. Sin ninguno que preguntar, ya quedó todo combinado.
   */
  async function alEntrar(): Promise<Perfil[]> {
    const remoto = await bajar().catch(() => null)
    const pendientes = remoto ? porGuardar(hogar.datos(), remoto) : []
    preguntando.value = pendientes.length > 0
    if (!pendientes.length) await sincronizar()
    return pendientes
  }

  /** La respuesta a esa pregunta: guardarlos en la cuenta o quitarlos de este dispositivo. */
  async function resolver(guardar: boolean, ids: string[]) {
    if (!guardar) hogar.aplicar(sinEstos(hogar.datos(), ids))
    preguntando.value = false
    await sincronizar()
  }

  /** Cerrar sesión, solo en este dispositivo: los perfiles se quedan en él, sin cuenta. */
  async function salir() {
    olvidar()
    await useSupabaseClient().auth.signOut({ scope: 'local' }).catch(() => {})
  }

  /**
   * Eliminar la cuenta y lo que guardaba; los perfiles se quedan en el dispositivo, sin cuenta. Si esa cuenta es también
   * de un educador o entra a Admin, la base borra solo lo del hogar y la cuenta sigue para lo demás.
   */
  async function eliminar(): Promise<boolean> {
    if (!cuenta.value) return false
    const { error } = await useSupabaseClient().rpc('hogar_eliminar_cuenta')
    if (error && !sesionVencida(error)) return false
    await salir()
    return !error
  }

  return { cuenta, comprobar, olvidar, pedirEnlace, guardarClave, entrar, sincronizar, alEntrar, resolver, salir, eliminar }
}

/** El aviso de un error de la cuenta; lo de la clave nombra la que se está escribiendo: el PIN o la contraseña. */
export function avisoDeCuenta(error: ErrorDeCuenta | null, t: (clave: string) => string, kind: SecretKind = 'pin') {
  const conPin = kind === 'pin'
  const claves: Record<ErrorDeCuenta, [string, 'danger' | 'warning']> = {
    correo: ['cuenta.errorCorreo', 'danger'],
    espera: ['cuenta.errorEspera', 'warning'],
    envio: ['cuenta.errorEnvio', 'danger'],
    enlace: ['cuenta.enlaceVencido', 'danger'],
    credenciales: [conPin ? 'cuenta.errorCredenciales' : 'cuenta.errorCredencialesContrasena', 'danger'],
    intentos: ['cuenta.errorIntentos', 'warning'],
    pin_invalido: [conPin ? 'cuenta.errorPin' : 'cuenta.errorContrasena', 'danger'],
    red: ['cuenta.errorRed', 'warning'],
  }
  if (!error) return null
  const [clave, tono] = claves[error] ?? claves.envio
  return { tono, texto: t(clave) }
}
