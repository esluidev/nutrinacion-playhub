import { combinar, porGuardar, sinEstos } from '~/utils/cuenta'
import type { PerfilDeCuenta } from '~/utils/cuenta'
import type { Perfil } from '~/utils/perfiles'

// La cuenta del adulto (0020, tarea 025; Luis, 2026-11-27 y 2026-11-28): opcional, una cuenta de Supabase Auth con su
// correo y, de contraseña, un PIN de 6 dígitos. La crea él mismo: el correo se confirma con un código que llega por
// correo (`enviar-codigo-hogar`) y con ese código elige su PIN; el mismo camino sirve para elegir uno nuevo. Sin
// bloqueo por intentos: si Supabase Auth limita los intentos seguidos, se avisa de esperar un momento. Con la cuenta,
// los perfiles, lo que terminó cada uno y dónde iba se guardan también en ella y bajan a cada dispositivo donde se
// entre (utils/cuenta.ts). La sesión la guarda el cliente de Supabase; aquí solo se recuerda de quién es, para saberlo
// al abrir la app. Si la sesión deja de valer, se olvida sin más: los perfiles se quedan en el dispositivo.
const CUENTA = 'playhub-hogar-cuenta'

export interface Cuenta { correo: string }

/** Lo que puede salir mal al pedir el código, confirmarlo o entrar. */
export type ErrorDeCuenta = 'correo' | 'espera' | 'envio' | 'credenciales' | 'intentos' | 'pin_invalido' | 'red'

const SEIS = /^\d{6}$/
const sinEspacios = (valor: string) => valor.replace(/[\s-]/g, '')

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

  /** Manda el código al correo: para crear la cuenta o para elegir un PIN nuevo. */
  async function pedirCodigo(correo: string): Promise<ErrorDeCuenta | null> {
    const limpio = correo.trim().toLowerCase()
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(limpio)) return 'correo'
    try {
      const { data, error } = await useSupabaseClient().functions.invoke('enviar-codigo-hogar', { body: { correo: limpio, idioma: locale.value } })
      if (error) return 'red'
      return data?.ok ? null : (data?.error as ErrorDeCuenta | undefined) ?? 'envio'
    }
    catch { return 'red' }
  }

  /**
   * Con el código del correo elige su PIN y entra (crear la cuenta o un PIN nuevo). El código confirma el correo y
   * vale una vez. Elegir el mismo PIN que ya tenía no es un error.
   */
  async function confirmar(correo: string, codigo: string, pin: string): Promise<ErrorDeCuenta | null> {
    if (!SEIS.test(sinEspacios(codigo))) return 'credenciales'
    if (!SEIS.test(sinEspacios(pin))) return 'pin_invalido'
    try {
      const auth = useSupabaseClient().auth
      const { data, error } = await auth.verifyOtp({ email: correo.trim().toLowerCase(), token: sinEspacios(codigo), type: 'recovery' })
      if (error) return falloDeAuth(error)
      const { error: errPin } = await auth.updateUser({ password: sinEspacios(pin) })
      if (errPin && errPin.code !== 'same_password') return falloDeAuth(errPin) === 'red' ? 'red' : 'envio'
      recordar(data.user?.email ?? correo.trim())
      return null
    }
    catch { return 'red' }
  }

  async function entrar(correo: string, pin: string): Promise<ErrorDeCuenta | null> {
    if (!correo.trim() || !SEIS.test(sinEspacios(pin))) return 'credenciales'
    try {
      const { data, error } = await useSupabaseClient().auth.signInWithPassword({ email: correo.trim().toLowerCase(), password: sinEspacios(pin) })
      if (error) return falloDeAuth(error)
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

  return { cuenta, comprobar, olvidar, pedirCodigo, confirmar, entrar, sincronizar, alEntrar, resolver, salir, eliminar }
}

/** El aviso de un error de la cuenta; `credenciales` dice otra cosa al escribir el código que al entrar con el PIN. */
export function avisoDeCuenta(error: ErrorDeCuenta | null, t: (clave: string) => string, alConfirmar = false) {
  const claves: Record<ErrorDeCuenta, [string, 'danger' | 'warning']> = {
    correo: ['cuenta.errorCorreo', 'danger'],
    espera: ['cuenta.errorEspera', 'warning'],
    envio: ['cuenta.errorEnvio', 'danger'],
    credenciales: [alConfirmar ? 'cuenta.errorCodigo' : 'cuenta.errorCredenciales', 'danger'],
    intentos: ['cuenta.errorIntentos', 'warning'],
    pin_invalido: ['cuenta.errorPin', 'danger'],
    red: ['cuenta.errorRed', 'warning'],
  }
  if (!error) return null
  const [clave, tono] = claves[error] ?? claves.envio
  return { tono, texto: t(clave) }
}
