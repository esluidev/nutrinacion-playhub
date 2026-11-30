import { describe, expect, it } from 'vitest'
import { destinoSoloTalleres } from '../app/utils/solo-talleres'

describe('destinoSoloTalleres — la app solo para unirse a talleres', () => {
  it('escribir el código y unirse con él se quedan donde están', () => {
    expect(destinoSoloTalleres('/code')).toBeNull()
    expect(destinoSoloTalleres('/code/K7M2QX')).toBeNull()
  })

  it('todo lo demás lleva a escribir el código', () => {
    for (const ruta of ['/', '/inicio', '/explorar', '/pais', '/perfiles/nuevo', '/jugar/abc', '/cuenta', '/cuenta/clave', '/ajustes', '/codigo']) {
      expect(destinoSoloTalleres(ruta), ruta).toBe('/code')
    }
  })
})
