import { describe, expect, it } from 'vitest'
import { archivoDeVoz, clavesDeEscena, clavesDeVoz, urlDeVoz } from '../app/runner/audio/voces'
import type { ManifiestoVoces } from '../app/runner/audio/voces'

const manifiesto: ManifiestoVoces = {
  es: { 'descubrimiento-intro': { dice: 'Toca un huevo y descubre su ave.', version: 2 } },
}

describe('urlDeVoz — dónde está cada grabación en el bucket', () => {
  it('el nombre lleva la clave y su versión', () => {
    expect(archivoDeVoz('descubrimiento-intro', 2)).toBe('descubrimiento-intro-v2.mp3')
  })

  it('arma la dirección pública por storyboard, idioma, clave y versión', () => {
    expect(urlDeVoz('http://127.0.0.1:54331/', 'clave-sb', 'es', 'descubrimiento-intro', manifiesto))
      .toBe('http://127.0.0.1:54331/storage/v1/object/public/audios/clave-sb/es/descubrimiento-intro-v2.mp3')
  })

  it('sin grabación en ese idioma, sin manifiesto o sin la dirección de Supabase, no hay dirección: habla el navegador', () => {
    expect(urlDeVoz('http://x', 'sb', 'en', 'descubrimiento-intro', manifiesto)).toBeUndefined()
    expect(urlDeVoz('http://x', 'sb', 'es', 'otra', manifiesto)).toBeUndefined()
    expect(urlDeVoz('http://x', 'sb', 'es', 'descubrimiento-intro', null)).toBeUndefined()
    expect(urlDeVoz('', 'sb', 'es', 'descubrimiento-intro', manifiesto)).toBeUndefined()
  })
})

describe('clavesDeEscena — lo que se baja al preparar una escena', () => {
  const escena = {
    meta: { instruction: { text: { es: 'Toca un huevo' }, audio: 'descubrimiento-intro' } },
    strings: { pista: { es: 'Sin grabación: solo se ve' } },
    defaults: { items: ['gallina'], traveler: 'huevo' },
  }
  const items = [
    { id: 'gallina', fact: { text: { es: 'Es de gallina' }, audio: 'descubrimiento-gallina' } },
    { id: 'huevo', name: { text: { es: 'Huevo' }, audio: 'huevo-nombre' } },
    { id: 'pato', fact: { text: { es: 'Es de pato' }, audio: 'descubrimiento-pato' } },
  ]

  it('las de la escena y las de los ítems que nombra en defaults, en orden', () => {
    expect(clavesDeEscena(escena, items)).toEqual(['descubrimiento-intro', 'descubrimiento-gallina', 'huevo-nombre'])
  })

  it('una clave que se repite se baja una vez', () => {
    expect(clavesDeVoz([{ text: { es: 'a' }, audio: 'x' }, { text: { es: 'a' }, audio: 'x' }])).toEqual(['x'])
  })
})
