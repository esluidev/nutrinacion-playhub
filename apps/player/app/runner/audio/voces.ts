import { esNarrado } from './voz'

// ─────────────────────────────────────────────────────────────────────────────
// Dónde está cada grabación (decisión 005; Luis, 2026-11-29). Las voces no van en el build: viven en el bucket
// `audios` de Supabase Storage, de lectura pública, en MP3 (48 kbps, mono), por storyboard e idioma:
//
//   audios/<clave del storyboard>/<idioma>/<clave>-v<versión>.mp3
//
// `audio.manifest.json`, en la carpeta del storyboard, dice por idioma qué dice cada grabación y su versión: lo
// escribe scripts/generate_audio.py al subirla. La versión cambia cada vez que se vuelve a grabar, así que lo que un
// aparato guardó con un nombre nunca queda viejo. Lógica PURA, con test.
// ─────────────────────────────────────────────────────────────────────────────

export const BUCKET_AUDIOS = 'audios'

/** Una grabación: lo que dice y su versión. */
export interface Grabacion {
  dice: string
  version: number
}

/** `audio.manifest.json` de un storyboard: por idioma, cada clave con su grabación. */
export type ManifiestoVoces = Record<string, Record<string, Grabacion>>

/** El nombre del archivo de una grabación: su clave y su versión (`descubrimiento-intro-v2.mp3`). */
export const archivoDeVoz = (clave: string, version: number) => `${clave}-v${version}.mp3`

/**
 * La dirección pública de una grabación en el bucket, o undefined si no hay dónde buscarla (sin la dirección de
 * Supabase) o el manifiesto no la tiene en ese idioma: entonces suena la voz del navegador.
 */
export function urlDeVoz(supabaseUrl: string, storyboard: string, locale: string, clave: string, manifiesto: ManifiestoVoces | null): string | undefined {
  const grabacion = manifiesto?.[locale]?.[clave]
  if (!supabaseUrl || !grabacion) return undefined
  return `${supabaseUrl.replace(/\/+$/, '')}/storage/v1/object/public/${BUCKET_AUDIOS}/${storyboard}/${locale}/${archivoDeVoz(clave, grabacion.version)}`
}

/** Las claves de grabación (`audio`) de los textos narrados de un valor del contenido, en orden y sin repetir. */
export function clavesDeVoz(valor: unknown, salida: string[] = []): string[] {
  if (esNarrado(valor)) {
    if (valor.audio && !salida.includes(valor.audio)) salida.push(valor.audio)
  }
  else if (Array.isArray(valor)) valor.forEach(v => clavesDeVoz(v, salida))
  else if (valor && typeof valor === 'object') Object.values(valor).forEach(v => clavesDeVoz(v, salida))
  return salida
}

/** Si un valor nombra un texto exacto en alguna parte (un id de ítem en `defaults`). */
function nombra(valor: unknown, id: string): boolean {
  if (valor === id) return true
  if (Array.isArray(valor)) return valor.some(v => nombra(v, id))
  if (valor && typeof valor === 'object') return Object.values(valor).some(v => nombra(v, id))
  return false
}

/**
 * Las grabaciones de una escena: las de su `scene.json` y las de los ítems de `datos.json` que nombra en `defaults`
 * (sus hojas dicen el nombre, el dato o la descripción del ítem). El runner las baja al preparar la escena.
 */
export function clavesDeEscena(escena: { defaults?: unknown }, items: readonly { id: string }[]): string[] {
  const salida = clavesDeVoz(escena)
  for (const item of items) if (nombra(escena.defaults, item.id)) clavesDeVoz(item, salida)
  return salida
}
