import { describe, expect, it } from 'vitest'
import { pinDigits, secretValid } from '@playhub/ui/app/utils/secret'

// La clave de la cuenta: un PIN de 6 dígitos o una contraseña (el kit: `UiSecretInput` para entrar, `UiSecretCreate`
// para elegirla y `UiPinInput`, las casillas de las dos).
describe('el PIN que se escribe o se pega', () => {
  it('se queda solo con los dígitos, hasta 6', () => {
    expect(pinDigits('246810')).toBe('246810')
    expect(pinDigits('246 810')).toBe('246810')
    expect(pinDigits('246-810')).toBe('246810')
    expect(pinDigits('24a6')).toBe('246')
    expect(pinDigits('24681099')).toBe('246810')
    expect(pinDigits(null)).toBe('')
  })
  it('con otro largo, el que se pida', () => {
    expect(pinDigits('12345678', 4)).toBe('1234')
  })
})

describe('si lo escrito vale como clave', () => {
  it('un PIN son exactamente 6 dígitos', () => {
    expect(secretValid('pin', '246810')).toBe(true)
    expect(secretValid('pin', '24681')).toBe(false)
    expect(secretValid('pin', '24681a')).toBe(false)
  })
  it('una contraseña, 6 caracteres o más, los que sean', () => {
    expect(secretValid('password', 'abc123')).toBe(true)
    expect(secretValid('password', '246810')).toBe(true)
    expect(secretValid('password', 'abc12')).toBe(false)
  })
})
