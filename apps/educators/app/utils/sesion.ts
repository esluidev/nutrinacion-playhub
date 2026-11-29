// Lógica pura de la sesión del educador (sin Nuxt): la ficha que devuelve la base y lo que se
// muestra de ella. Tiene tests en tests/sesion.test.ts.

export interface Organizacion {
  id: number
  nombre: string
}

/** La ficha del educador (educador_sesion): una misma persona puede trabajar en varias organizaciones. */
export interface Educador {
  nombre: string
  apellido: string | null
  correo: string
  idioma: 'es' | 'en'
  organizaciones: Organizacion[]
}

/** Respuesta de educador_acceso (0019): de quién es la invitación y si ese correo ya tiene cuenta. */
export type RespuestaAcceso =
  | { ok: true, correo: string, nombre: string, organizacion: string, tiene_cuenta: boolean, expira_en: string }
  | { ok: false, error: 'no_vale' }

export function nombreCompleto(educador: Educador): string {
  return [educador.nombre, educador.apellido].filter(Boolean).join(' ')
}

/** Lo que Supabase Auth dice al no dejar entrar, en lo que le importa a Educators. */
export type FalloDeAuth = 'credenciales' | 'espera' | 'red'

/** Lo que se lee de un error de Supabase Auth. */
export interface ErrorDeAuth { name?: string, status?: number, code?: string }

/**
 * Por qué Auth no dejó entrar o no aceptó un enlace: sin conexión (`red`), demasiados intentos seguidos desde esta
 * conexión (`espera`: el límite de Supabase, que se levanta solo; no es un bloqueo de la cuenta) o, lo demás, un correo,
 * un PIN o un enlace que no valen.
 */
export function falloDeAuth(error: ErrorDeAuth): FalloDeAuth {
  if (error.name === 'AuthRetryableFetchError' || error.status === 0) return 'red'
  if (error.status === 429 || error.code === 'over_request_rate_limit') return 'espera'
  return 'credenciales'
}

/**
 * Por qué Auth no canjeó el enlace del correo (el de «Olvidé Mi PIN»): venció o ya se usó (`enlace`: vale 15 minutos y
 * una vez) o, lo de siempre, esperar un momento o la conexión.
 */
export function falloDelEnlace(error: ErrorDeAuth): 'enlace' | 'espera' | 'red' {
  const fallo = falloDeAuth(error)
  return fallo === 'credenciales' ? 'enlace' : fallo
}

/**
 * Por qué Auth no guardó la clave nueva. Elegir la misma que ya tenía no es un error (`null`); una que Auth no acepta
 * como clave es `pin_invalido`, y lo demás, esperar un momento o la conexión.
 */
export function falloAlGuardarClave(error: ErrorDeAuth | null): 'pin_invalido' | 'espera' | 'red' | null {
  if (!error || error.code === 'same_password') return null
  if (error.code === 'weak_password') return 'pin_invalido'
  return falloDeAuth(error) === 'espera' ? 'espera' : 'red'
}
