import { describe, expect, it } from 'vitest'
import { falloDeAuth, nombreCompleto } from '~/utils/sesion'
import type { Educador } from '~/utils/sesion'

// La ficha de María en el seed local (educador_sesion): una organización.
const MARIA: Educador = {
  nombre: 'María',
  apellido: 'López',
  correo: 'maria@ejemplo.test',
  idioma: 'es',
  organizaciones: [{ id: 1, nombre: 'Fundación Centro' }],
}

describe('ficha del educador', () => {
  it('nombre completo, aunque no tenga apellido', () => {
    expect(nombreCompleto(MARIA)).toBe('María López')
    expect(nombreCompleto({ ...MARIA, apellido: null })).toBe('María')
  })
})

// Lo que responde Supabase Auth al no dejar entrar (0019): solo importa si fue la conexión, el límite de intentos o
// las credenciales. Ninguno es un bloqueo de la cuenta.
describe('por qué Auth no dejó entrar', () => {
  it('sin conexión', () => {
    expect(falloDeAuth({ name: 'AuthRetryableFetchError', status: 0 })).toBe('red')
    expect(falloDeAuth({ status: 0 })).toBe('red')
  })
  it('demasiados intentos seguidos desde esta conexión: se espera, no se bloquea', () => {
    expect(falloDeAuth({ name: 'AuthApiError', status: 429, code: 'over_request_rate_limit' })).toBe('espera')
    expect(falloDeAuth({ status: 429 })).toBe('espera')
  })
  it('lo demás es un correo, un PIN o un código que no son', () => {
    expect(falloDeAuth({ name: 'AuthApiError', status: 400, code: 'invalid_credentials' })).toBe('credenciales')
    expect(falloDeAuth({ name: 'AuthApiError', status: 403, code: 'otp_expired' })).toBe('credenciales')
  })
})
