import { describe, expect, it } from 'vitest'
import { falloAlGuardarClave, falloDeAuth, falloDelEnlace, nombreCompleto } from '~/utils/sesion'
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
  it('lo demás es un correo, un PIN o un enlace que no valen', () => {
    expect(falloDeAuth({ name: 'AuthApiError', status: 400, code: 'invalid_credentials' })).toBe('credenciales')
    expect(falloDeAuth({ name: 'AuthApiError', status: 403, code: 'otp_expired' })).toBe('credenciales')
  })
})

// El enlace del correo de «Olvidé Mi PIN» (`/clave`): vale 15 minutos y una vez, y se canjea al guardar la clave.
describe('por qué Auth no canjeó el enlace del correo', () => {
  it('vencido o ya usado: solo queda pedir otro', () => {
    expect(falloDelEnlace({ name: 'AuthApiError', status: 403, code: 'otp_expired' })).toBe('enlace')
    expect(falloDelEnlace({ name: 'AuthApiError', status: 400, code: 'validation_failed' })).toBe('enlace')
  })
  it('sin conexión o con demasiados intentos seguidos, el enlace sigue valiendo', () => {
    expect(falloDelEnlace({ name: 'AuthRetryableFetchError', status: 0 })).toBe('red')
    expect(falloDelEnlace({ status: 429, code: 'over_request_rate_limit' })).toBe('espera')
  })
})

// La clave nueva, ya confirmada por `UiSecretCreate`: lo que responde Auth al guardarla.
describe('por qué Auth no guardó la clave nueva', () => {
  it('guardada, o la misma que ya tenía: no es un error', () => {
    expect(falloAlGuardarClave(null)).toBeNull()
    expect(falloAlGuardarClave({ name: 'AuthApiError', status: 422, code: 'same_password' })).toBeNull()
  })
  it('una que Auth no acepta como clave se dice en su campo', () => {
    expect(falloAlGuardarClave({ name: 'AuthWeakPasswordError', status: 422, code: 'weak_password' })).toBe('pin_invalido')
  })
  it('lo demás es esperar un momento o la conexión', () => {
    expect(falloAlGuardarClave({ status: 429 })).toBe('espera')
    expect(falloAlGuardarClave({ name: 'AuthRetryableFetchError', status: 0 })).toBe('red')
    expect(falloAlGuardarClave({ name: 'AuthSessionMissingError', status: 400 })).toBe('red')
  })
})
