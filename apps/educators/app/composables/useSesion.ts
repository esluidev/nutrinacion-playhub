import datos from '~/fixtures/talleres.json'
import type { Educador, FalloDeAuth, RespuestaAcceso } from '~/utils/sesion'
import { falloDeAuth } from '~/utils/sesion'
import { isSupabaseConfigured, sesionNoValida, useSupabaseClient } from '~/utils/supabase'
import { codigoValido, correoValido, normalizarCodigo } from '~/utils/talleres'

// Sesión del educador (0019): una cuenta de Supabase Auth, su correo y su PIN de 6 dígitos como contraseña, la misma
// para todas sus organizaciones. Nadie se registra solo: una organización lo invita y el enlace (`/acceso/<token>`) le
// deja elegir su PIN o, si ya tiene cuenta, entrar y aceptar. El PIN olvidado se elige otra vez con un código que llega
// al correo (`/pin`). Quien también entra a Admin usa aquí su contraseña de Admin: es la misma cuenta.
// La sesión la guarda y la renueva el cliente de Supabase; la ficha (educador_sesion), solo en memoria.
// Sin Supabase configurado (modo demo), cualquier correo con 6 dígitos entra como el educador de fixtures/.

// Que hay una sesión en este dispositivo, para saberlo al abrir la app sin esperar a Auth (y sin conexión).
const DENTRO = 'playhub-educadores-dentro'

export type ErrorEntrada = 'correo' | 'pin' | 'sin_acceso' | FalloDeAuth
export type ResultadoEntrada = 'dentro' | ErrorEntrada
// La invitación: de quién es (para mostrarlo) y qué pasó al aceptarla.
export interface InfoAcceso { correo: string, nombre: string, organizacion: string, tieneCuenta: boolean }
export type ResultadoAcceso = 'dentro' | 'no_vale' | 'tiene_cuenta' | 'pin' | 'pin_invalido' | 'no_coinciden' | FalloDeAuth
// 'sesion': la sesión ya no valía y la app vuelve a «Entrar».
export type ErrorPin = 'pin_actual' | 'pin_invalido' | 'no_coinciden' | 'espera' | 'red' | 'sesion'
export type ErrorCodigo = 'correo' | 'codigo' | 'pin_invalido' | 'no_coinciden' | 'sin_acceso' | 'envio' | 'espera' | 'red'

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

  /** Entra con su correo y su PIN; `conContrasena`, quien también entra a Admin y usa esa contraseña. */
  async function entrar(correo: string, pin: string, conContrasena = false): Promise<ResultadoEntrada> {
    if (!correoValido(correo)) return 'correo'
    if (conContrasena ? !pin : !codigoValido(pin)) return 'pin'
    if (demo) {
      abrir({ ...(datos.educador as Educador), correo: correo.trim() })
      return 'dentro'
    }
    const { error } = await useSupabaseClient().auth.signInWithPassword({
      email: correo.trim().toLowerCase(),
      password: conContrasena ? pin : normalizarCodigo(pin),
    })
    if (error) return falloDeAuth(error)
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

  /** Sin cuenta todavía: elige su PIN, la invitación crea su cuenta y entra. El enlace vale una vez. */
  async function aceptarConPin(enlace: string, correo: string, pin: string, repetido: string): Promise<ResultadoAcceso> {
    if (!codigoValido(pin)) return 'pin_invalido'
    if (normalizarCodigo(pin) !== normalizarCodigo(repetido)) return 'no_coinciden'
    if (demo) {
      abrir(datos.educador as Educador)
      return 'dentro'
    }
    const { data, error } = await useSupabaseClient().functions.invoke('crear-cuenta-educador', {
      body: { token: enlace, pin: normalizarCodigo(pin) },
    })
    const r = data as { ok?: boolean, error?: string } | null
    if (error || !r) return 'red'
    if (!r.ok) return r.error === 'tiene_cuenta' || r.error === 'pin_invalido' || r.error === 'no_vale' ? r.error : 'red'
    const resultado = await entrar(correo, pin)
    return resultado === 'dentro' ? 'dentro' : resultado === 'espera' ? 'espera' : 'red'
  }

  /** Con cuenta: entra (si no lo estaba ya) y acepta la invitación de su correo. */
  async function aceptarEntrando(enlace: string, correo: string, pin: string | null, conContrasena = false): Promise<ResultadoAcceso> {
    if (demo) {
      abrir(datos.educador as Educador)
      return 'dentro'
    }
    const supabase = useSupabaseClient()
    if (pin !== null) {
      if (conContrasena ? !pin : !codigoValido(pin)) return 'pin'
      const { error } = await supabase.auth.signInWithPassword({
        email: correo.trim().toLowerCase(),
        password: conContrasena ? pin : normalizarCodigo(pin),
      })
      if (error) return falloDeAuth(error)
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

  // Cambiar el PIN desde la cuenta, en dos pasos: primero confirma que es él con el actual (entra otra vez con él:
  // la sesión puede haber quedado abierta en una tableta compartida) y después elige el nuevo. Al cambiarlo, Auth
  // cierra sus demás sesiones.
  async function verificarPin(actual: string): Promise<ErrorPin | null> {
    if (!actual) return 'pin_actual'
    if (demo) return null
    if (!educador.value) {
      await caducada()
      return 'sesion'
    }
    const { error } = await useSupabaseClient().auth.signInWithPassword({ email: educador.value.correo, password: normalizarCodigo(actual) })
    if (!error) return null
    const fallo = falloDeAuth(error)
    return fallo === 'credenciales' ? 'pin_actual' : fallo
  }

  async function cambiarPin(actual: string, pin: string, repetido: string): Promise<ErrorPin | null> {
    if (!codigoValido(pin)) return 'pin_invalido'
    if (normalizarCodigo(pin) !== normalizarCodigo(repetido)) return 'no_coinciden'
    if (demo) return null
    const fallo = await verificarPin(actual)
    if (fallo) return fallo
    return (await guardarPin(pin)) ? null : 'red'
  }

  // El PIN nuevo de la sesión abierta. Elegir el mismo que ya tenía no es un error.
  async function guardarPin(pin: string): Promise<boolean> {
    const { error } = await useSupabaseClient().auth.updateUser({ password: normalizarCodigo(pin) })
    return !error || error.code === 'same_password'
  }

  /** «Olvidé mi PIN»: pide el código de 6 dígitos que llega a su correo. No dice si el correo tiene cuenta. */
  async function pedirCodigo(correo: string, idioma: string): Promise<ErrorCodigo | null> {
    if (!correoValido(correo)) return 'correo'
    if (demo) return null
    const { data, error } = await useSupabaseClient().functions.invoke('enviar-codigo-pin', {
      body: { correo: correo.trim().toLowerCase(), idioma },
    })
    const r = data as { ok?: boolean, error?: string } | null
    if (error || !r) return 'red'
    if (r.ok) return null
    return r.error === 'correo' ? 'correo' : 'envio'
  }

  /** Con el código del correo, elige su PIN nuevo y entra. */
  async function confirmarCodigo(correo: string, codigo: string, pin: string, repetido: string): Promise<ErrorCodigo | null> {
    if (!codigoValido(codigo)) return 'codigo'
    if (!codigoValido(pin)) return 'pin_invalido'
    if (normalizarCodigo(pin) !== normalizarCodigo(repetido)) return 'no_coinciden'
    if (demo) {
      abrir({ ...(datos.educador as Educador), correo: correo.trim() })
      return null
    }
    const { error } = await useSupabaseClient().auth.verifyOtp({
      email: correo.trim().toLowerCase(),
      token: normalizarCodigo(codigo),
      type: 'recovery',
    })
    if (error) {
      const fallo = falloDeAuth(error)
      return fallo === 'credenciales' ? 'codigo' : fallo
    }
    if (!(await guardarPin(pin))) return 'red'
    const resultado = await traerFicha()
    return resultado === 'dentro' ? null : resultado
  }

  return {
    dentro, educador, demo, entrar, infoAcceso, correoDeLaSesion, aceptarConPin, aceptarEntrando,
    comprobar, caducada, salir, verificarPin, cambiarPin, pedirCodigo, confirmarCodigo, olvidar,
  }
}
