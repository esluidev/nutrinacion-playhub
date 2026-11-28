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

/**
 * Por qué Auth no dejó entrar o no aceptó un código: sin conexión (`red`), demasiados intentos seguidos desde esta
 * conexión (`espera`: el límite de Supabase, que se levanta solo; no es un bloqueo de la cuenta) o, lo demás, un correo,
 * un PIN o un código que no son.
 */
export function falloDeAuth(error: { name?: string, status?: number, code?: string }): FalloDeAuth {
  if (error.name === 'AuthRetryableFetchError' || error.status === 0) return 'red'
  if (error.status === 429 || error.code === 'over_request_rate_limit') return 'espera'
  return 'credenciales'
}
