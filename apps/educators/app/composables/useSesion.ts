import datos from '~/fixtures/talleres.json'
import type { Educador, FalloDeAuth, RespuestaAcceso } from '~/utils/sesion'
import { falloAlGuardarClave, falloDeAuth, falloDelEnlace } from '~/utils/sesion'
import { secretValid } from '@playhub/ui/app/utils/secret'
import type { SecretKind } from '@playhub/ui/app/utils/secret'
import { isSupabaseConfigured, sesionNoValida, useSupabaseClient } from '~/utils/supabase'
import { codigoValido, correoValido } from '~/utils/talleres'

// Sesión del educador (0019): una cuenta de Supabase Auth, la misma para todas sus organizaciones y para Admin y la app
// del hogar. Su clave es una sola y puede ser un PIN de 6 dígitos o una contraseña (0021): la elige él; para entrar,
// `UiSecretInput` deja escribir cualquiera de las dos, y para elegirla, `UiSecretCreate` la pide dos veces (por eso
// aquí llega ya confirmada). Nadie se registra solo: una organización lo invita y el enlace (`/acceso/<token>`) le deja
// elegir su clave o, si ya tiene cuenta, entrar y aceptar. La clave olvidada se elige otra vez con un enlace que llega
// al correo: `/pin` lo pide y `/clave` es lo que abre (un enlace y no un código que se copia: Luis, 2026-11-28).
// La sesión la guarda y la renueva el cliente de Supabase; la ficha (educador_sesion), solo en memoria.
// Sin Supabase configurado (modo demo), cualquier correo con 6 dígitos entra como el educador de fixtures/.

// Que hay una sesión en este dispositivo, para saberlo al abrir la app sin esperar a Auth (y sin conexión).
const DENTRO = 'playhub-educadores-dentro'

export type ErrorEntrada = 'correo' | 'pin' | 'sin_acceso' | FalloDeAuth
export type ResultadoEntrada = 'dentro' | ErrorEntrada
// La invitación: de quién es (para mostrarlo) y qué pasó al aceptarla.
export interface InfoAcceso { correo: string, nombre: string, organizacion: string, tieneCuenta: boolean }
export type ResultadoAcceso = 'dentro' | 'no_vale' | 'tiene_cuenta' | 'pin' | 'pin_invalido' | FalloDeAuth
// 'sesion': la sesión ya no valía y la app vuelve a «Entrar».
export type ErrorPin = 'pin_actual' | 'pin_invalido' | 'espera' | 'red' | 'sesion'
// La clave olvidada: al pedir el enlace y al elegir la clave con él. 'enlace': venció o ya se usó.
export type ErrorEnlace = 'correo' | 'enlace' | 'pin_invalido' | 'sin_acceso' | 'envio' | 'espera' | 'red'

function leerDentro(): boolean {
  try { return localStorage.getItem(DENTRO) === '1' }
  catch { return false }
}

function guardarDentro(dentro: boolean) {
  try {
    if (dentro) localStorage.setItem(DENTRO, '1')
    else localStorage.removeItem(DENTRO)
  }
  catch { /* sin almacenamiento: la sesión dura lo que la pestaña */ }
}

// Una sola comprobación de la sesión a la vez (el middleware la pide en cada navegación).
let comprobando: Promise<void> | null = null

export function useSesion() {
  const dentro = useState<boolean>('sesion-dentro', () => (import.meta.client ? leerDentro() : false))
  const educador = useState<Educador | null>('educador', () => null)
  const demo = !isSupabaseConfigured()
  // Con qué se entró la última vez en este dispositivo (PIN o contraseña): lo nombran el selector y los botones.
  const tipoRecordado = useSecretKind('pin')
  const { locale } = useT()
  // El enlace de la clave olvidada vale una vez: canjeado, si guardar la clave falla, el reintento usa la sesión que
  // ya abrió.
  const canjeado = useState<string | null>('enlace-canjeado', () => null)

  function abrir(ficha: Educador) {
    dentro.value = true
    educador.value = ficha
    guardarDentro(true)
  }

  // Olvida la sesión en este dispositivo, con lo que se cargó con ella.
  function olvidar() {
    dentro.value = false
    educador.value = null
    guardarDentro(false)
    clearNuxtState(['talleres', 'talleres-carga', 'guias'], { reset: true })
  }

  // Cierra la sesión de Auth solo en este navegador: en sus otros dispositivos sigue abierta.
  async function cerrar() {
    olvidar()
    if (!demo) await useSupabaseClient().auth.signOut({ scope: 'local' })
  }

  // Con la sesión de Auth abierta, la ficha. Una cuenta que no es de un educador activo (solo entra a Admin, o la
  // organización lo dio de baja) no se queda dentro.
  async function traerFicha(): Promise<'dentro' | 'sin_acceso' | 'red'> {
    const { data, error } = await useSupabaseClient().rpc('educador_sesion')
    if (sesionNoValida(error)) {
      await cerrar()
      return 'sin_acceso'
    }
    if (error || !data) return 'red'
    abrir(data as unknown as Educador)
    return 'dentro'
  }

  /** Entra con su correo y su clave: su PIN de 6 dígitos o su contraseña (`kind`, lo que marca el selector). */
  async function entrar(correo: string, clave: string, kind: SecretKind = 'pin'): Promise<ResultadoEntrada> {
    if (!correoValido(correo)) return 'correo'
    if (kind === 'pin' ? !codigoValido(clave) : !clave) return 'pin'
    if (demo) {
      abrir({ ...(datos.educador as Educador), correo: correo.trim() })
      return 'dentro'
    }
    const { error } = await useSupabaseClient().auth.signInWithPassword({ email: correo.trim().toLowerCase(), password: clave })
    if (error) return falloDeAuth(error)
    tipoRecordado.value = kind
    return traerFicha()
  }

  /** De quién es la invitación (0019): su correo, su nombre, quién lo invita y si ese correo ya tiene cuenta. */
  async function infoAcceso(enlace: string): Promise<InfoAcceso | 'no_vale' | 'red'> {
    if (demo) {
      const e = datos.educador as Educador
      return { correo: e.correo, nombre: e.nombre, organizacion: e.organizaciones[0]?.nombre ?? '', tieneCuenta: false }
    }
    const { data, error } = await useSupabaseClient().rpc('educador_acceso', { p_token: enlace })
    if (error || !data) return 'red'
    const r = data as unknown as RespuestaAcceso
    if (!r.ok) return 'no_vale'
    return { correo: r.correo, nombre: r.nombre, organizacion: r.organizacion, tieneCuenta: r.tiene_cuenta }
  }

  /** El correo de la sesión abierta en este navegador, si la hay: la invitación puede ser para esa cuenta. */
  async function correoDeLaSesion(): Promise<string | null> {
    if (demo) return null
    const { data } = await useSupabaseClient().auth.getSession()
    return data.session?.user.email?.toLowerCase() ?? null
  }

  /**
   * Sin cuenta todavía: elige su clave (PIN o contraseña, ya confirmada), la invitación crea su cuenta y entra. El
   * enlace vale una vez.
   */
  async function aceptarNueva(enlace: string, correo: string, clave: string, kind: SecretKind): Promise<ResultadoAcceso> {
    if (!secretValid(kind, clave)) return 'pin_invalido'
    if (demo) {
      abrir(datos.educador as Educador)
      return 'dentro'
    }
    const { data, error } = await useSupabaseClient().functions.invoke('crear-cuenta-educador', { body: { token: enlace, clave } })
    const r = data as { ok?: boolean, error?: string } | null
    if (error || !r) return 'red'
    if (!r.ok) return r.error === 'tiene_cuenta' || r.error === 'no_vale' ? r.error : r.error === 'clave_invalida' ? 'pin_invalido' : 'red'
    const resultado = await entrar(correo, clave, kind)
    return resultado === 'dentro' ? 'dentro' : resultado === 'espera' ? 'espera' : 'red'
  }

  /** Con cuenta: entra (si no lo estaba ya; `clave` null) y acepta la invitación de su correo. */
  async function aceptarEntrando(enlace: string, correo: string, clave: string | null, kind: SecretKind = 'pin'): Promise<ResultadoAcceso> {
    if (demo) {
      abrir(datos.educador as Educador)
      return 'dentro'
    }
    const supabase = useSupabaseClient()
    if (clave !== null) {
      if (kind === 'pin' ? !codigoValido(clave) : !clave) return 'pin'
      const { error } = await supabase.auth.signInWithPassword({ email: correo.trim().toLowerCase(), password: clave })
      if (error) return falloDeAuth(error)
      tipoRecordado.value = kind
    }
    const { data, error } = await supabase.rpc('educador_aceptar_acceso', { p_token: enlace })
    const r = data as { ok?: boolean, error?: string } | null
    if (error || !r) return 'red'
    // Ya era educador de esa organización: la invitación sobraba, pero está dentro.
    if (!r.ok && r.error !== 'ya_es_educador') return 'no_vale'
    return (await traerFicha()) === 'dentro' ? 'dentro' : 'red'
  }

  /** Lee la sesión guardada y trae la ficha; si ya no vale, la olvida. Sin conexión, la conserva. */
  async function comprobar(): Promise<void> {
    if (educador.value) return
    comprobando ??= (async () => {
      if (demo) {
        if (dentro.value) educador.value = datos.educador as Educador
        return
      }
      const { data, error } = await useSupabaseClient().auth.getSession()
      if (!data.session) {
        // Sin sesión guardada. Si Auth no respondió al renovarla (sin conexión), sigue como estaba.
        if (!error || falloDeAuth(error) !== 'red') olvidar()
        return
      }
      dentro.value = true
      guardarDentro(true)
      await traerFicha()
    })().finally(() => (comprobando = null))
    return comprobando
  }

  /** La sesión ya no vale (la cerró Auth, o la cuenta dejó de ser de un educador): vuelta a «Entrar». */
  async function caducada() {
    await cerrar()
    await navigateTo('/entrar')
  }

  async function salir() {
    await cerrar()
    await navigateTo('/entrar')
  }

  // Cambiar la clave desde la cuenta, en dos pasos: primero confirma que es él con la actual (entra otra vez con
  // ella: la sesión puede haber quedado abierta en una tableta compartida) y después elige la nueva, PIN o contraseña,
  // que llega ya confirmada. Al cambiarla, Auth cierra sus demás sesiones.
  async function verificarClave(actual: string): Promise<ErrorPin | null> {
    if (!actual) return 'pin_actual'
    if (demo) return null
    if (!educador.value) {
      await caducada()
      return 'sesion'
    }
    const { error } = await useSupabaseClient().auth.signInWithPassword({ email: educador.value.correo, password: actual })
    if (!error) return null
    const fallo = falloDeAuth(error)
    return fallo === 'credenciales' ? 'pin_actual' : fallo
  }

  async function cambiarClave(actual: string, clave: string, kind: SecretKind): Promise<ErrorPin | null> {
    if (!secretValid(kind, clave)) return 'pin_invalido'
    if (demo) return null
    const fallo = await verificarClave(actual)
    if (fallo) return fallo
    const rechazo = await guardarClave(clave)
    if (rechazo) return rechazo
    tipoRecordado.value = kind
    return null
  }

  // La clave nueva de la sesión abierta; devuelve por qué Auth no la guardó. Elegir la misma que ya tenía no es un error.
  async function guardarClave(clave: string): Promise<'pin_invalido' | 'espera' | 'red' | null> {
    const { error } = await useSupabaseClient().auth.updateUser({ password: clave })
    return falloAlGuardarClave(error)
  }

  /**
   * «Olvidé mi clave»: manda a su correo el enlace para elegir otra (15 minutos y una vez), que abre `/clave` de
   * Educators. No dice si el correo tiene cuenta.
   */
  async function pedirEnlace(correo: string): Promise<ErrorEnlace | null> {
    if (!correoValido(correo)) return 'correo'
    if (demo) return null
    const { data, error } = await useSupabaseClient().functions.invoke('enviar-enlace-clave', {
      body: { correo: correo.trim().toLowerCase(), idioma: locale.value, app: 'educators' },
    })
    const r = data as { ok?: boolean, error?: string } | null
    if (error || !r) return 'red'
    if (r.ok) return null
    return r.error === 'correo' ? 'correo' : 'envio'
  }

  /**
   * Con el enlace del correo (`token`, su `token_hash`) elige su clave nueva (PIN o contraseña, ya confirmada) y entra.
   * El enlace se canjea aquí, al guardar, y no al abrir la página, para que la vista previa de un correo o de un chat
   * no lo gaste. Vale una vez: vencido o ya usado es `enlace`.
   */
  async function guardarClaveConEnlace(token: string, clave: string, kind: SecretKind): Promise<ErrorEnlace | null> {
    if (!token) return 'enlace'
    if (!secretValid(kind, clave)) return 'pin_invalido'
    if (demo) {
      abrir(datos.educador as Educador)
      return null
    }
    if (canjeado.value !== token) {
      const { data, error } = await useSupabaseClient().auth.verifyOtp({ token_hash: token, type: 'recovery' })
      if (error) return falloDelEnlace(error)
      canjeado.value = token
      // El enlace puede abrirse donde otra persona dejó su sesión (una tableta compartida): lo de ella no se queda.
      if (educador.value && educador.value.correo.toLowerCase() !== data.user?.email?.toLowerCase()) olvidar()
    }
    const rechazo = await guardarClave(clave)
    if (rechazo) return rechazo
    tipoRecordado.value = kind
    const resultado = await traerFicha()
    // Una cuenta que no es de un educador: `traerFicha` cerró la sesión que abrió el enlace, y con él ya no se reintenta.
    if (resultado === 'sin_acceso') canjeado.value = null
    return resultado === 'dentro' ? null : resultado
  }

  return {
    dentro, educador, demo, entrar, infoAcceso, correoDeLaSesion, aceptarNueva, aceptarEntrando,
    comprobar, caducada, salir, verificarClave, cambiarClave, pedirEnlace, guardarClaveConEnlace, olvidar,
  }
}
