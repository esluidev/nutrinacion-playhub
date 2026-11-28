import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { esperaDeReintento, preguntarDireccionDePlayer } from '../app/utils/direccion-de-player'
import type { LecturaDeDirecciones } from '../app/utils/direccion-de-player'

const conPlayer: LecturaDeDirecciones = { data: [{ clave: 'player_url', valor: 'https://player.nutrinacion.com/' }], error: null }
const sinSenal: LecturaDeDirecciones = { data: null, error: { message: 'TypeError: Failed to fetch' } }

/** Una base que responde, en orden, lo que se le da; la última respuesta se repite. */
function base(...respuestas: LecturaDeDirecciones[]) {
  let n = 0
  return vi.fn(async () => respuestas[Math.min(n++, respuestas.length - 1)]!)
}

describe('la dirección de Player', () => {
  beforeEach(() => vi.useFakeTimers())
  afterEach(() => vi.useRealTimers())

  it('la primera respuesta basta', async () => {
    const leer = base(conPlayer)
    const alSaber = vi.fn()
    preguntarDireccionDePlayer(leer, alSaber)
    await vi.runAllTimersAsync()
    expect(alSaber).toHaveBeenCalledExactlyOnceWith('https://player.nutrinacion.com')
    expect(leer).toHaveBeenCalledTimes(1)
  })

  it('sin señal al abrir, vuelve a preguntar hasta saberla', async () => {
    const leer = base(sinSenal, sinSenal, conPlayer)
    const alSaber = vi.fn()
    preguntarDireccionDePlayer(leer, alSaber)
    await vi.advanceTimersByTimeAsync(0)
    expect(alSaber).not.toHaveBeenCalled()

    await vi.advanceTimersByTimeAsync(1000)
    expect(leer).toHaveBeenCalledTimes(2)
    expect(alSaber).not.toHaveBeenCalled()

    await vi.advanceTimersByTimeAsync(2000)
    expect(leer).toHaveBeenCalledTimes(3)
    expect(alSaber).toHaveBeenCalledExactlyOnceWith('https://player.nutrinacion.com')
  })

  it('una lectura que lanza cuenta como sin señal', async () => {
    const leer = vi.fn<() => Promise<LecturaDeDirecciones>>()
      .mockRejectedValueOnce(new Error('sin red'))
      .mockResolvedValue(conPlayer)
    const alSaber = vi.fn()
    preguntarDireccionDePlayer(leer, alSaber)
    await vi.advanceTimersByTimeAsync(1000)
    expect(alSaber).toHaveBeenCalledExactlyOnceWith('https://player.nutrinacion.com')
  })

  it('al recuperar la conexión pregunta sin esperar', async () => {
    const leer = base(sinSenal, sinSenal, sinSenal, sinSenal, conPlayer)
    const alSaber = vi.fn()
    const pregunta = preguntarDireccionDePlayer(leer, alSaber)
    await vi.advanceTimersByTimeAsync(1000 + 2000 + 5000)
    expect(leer).toHaveBeenCalledTimes(4)

    pregunta.ahora()
    await vi.advanceTimersByTimeAsync(0)
    expect(alSaber).toHaveBeenCalledExactlyOnceWith('https://player.nutrinacion.com')
  })

  it('ya sabida, no vuelve a preguntar', async () => {
    const leer = base(conPlayer)
    const pregunta = preguntarDireccionDePlayer(leer, vi.fn())
    await vi.runAllTimersAsync()
    pregunta.ahora()
    await vi.runAllTimersAsync()
    expect(leer).toHaveBeenCalledTimes(1)
  })

  it('si la base responde y no la tiene, es null y no insiste', async () => {
    const leer = base({ data: [{ clave: 'admin_url', valor: 'https://admin.nutrinacion.com' }], error: null })
    const alSaber = vi.fn()
    preguntarDireccionDePlayer(leer, alSaber)
    await vi.runAllTimersAsync()
    expect(alSaber).toHaveBeenCalledExactlyOnceWith(null)
    expect(leer).toHaveBeenCalledTimes(1)
  })

  it('las esperas: 1 s, 2 s, 5 s y después cada 10 s', () => {
    expect([1, 2, 3, 4, 9].map(esperaDeReintento)).toEqual([1000, 2000, 5000, 10000, 10000])
  })
})
