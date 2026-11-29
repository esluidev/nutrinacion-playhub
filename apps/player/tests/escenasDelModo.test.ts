import { describe, expect, it } from 'vitest'
import { escenasDelModo } from '../app/runner/escenasDelModo'
import type { TemplateName } from '../app/runner/types'

const escena = (folder: string, template?: TemplateName) => ({ folder, json: { template } })

// El huevo, con sus nueve escenas en el orden de la estructura de Alimentación.
const huevo = [
  escena('bienvenida', 'anuncio'),
  escena('origen', 'historia'),
  escena('descubrimiento', 'destapar'),
  escena('propiedades', 'abrir'),
  escena('hidratacion', 'beber'),
  escena('preparacion', 'estaciones'),
  escena('beneficio', 'comer'),
  escena('retroalimentacion', 'repasar'),
  escena('despedida', 'resumen'),
]
const carpetas = (scenes: { folder: string }[]) => scenes.map(s => s.folder)

describe('escenasDelModo', () => {
  it('en casa quita las escenas del taller en grupo y conserva el orden', () => {
    expect(carpetas(escenasDelModo(huevo, 'home'))).toEqual(['origen', 'descubrimiento', 'propiedades', 'preparacion', 'beneficio'])
  })

  it('en los demás modos salen todas', () => {
    for (const mode of ['educator', 'device', 'preview', 'rehearsal'] as const) {
      expect(carpetas(escenasDelModo(huevo, mode))).toEqual(carpetas(huevo))
    }
  })

  it('una escena con su propio scene.vue, sin plantilla, sale también en casa', () => {
    expect(carpetas(escenasDelModo([escena('bienvenida', 'anuncio'), escena('propia')], 'home'))).toEqual(['propia'])
  })

  it('en casa nunca queda vacío', () => {
    const soloDelTaller = [escena('bienvenida', 'anuncio'), escena('despedida', 'resumen')]
    expect(carpetas(escenasDelModo(soloDelTaller, 'home'))).toEqual(['bienvenida', 'despedida'])
  })
})
