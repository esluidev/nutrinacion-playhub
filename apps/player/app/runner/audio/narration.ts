import type { InjectionKey } from 'vue'
import { muted } from './settings'
import { cancelSpeech, speak, speechActive } from './speech'
import { urlDeVoz } from './voces'
import type { ManifiestoVoces } from './voces'
import type { Voz } from './voz'

// ─────────────────────────────────────────────────────────────────────────────
// La narración: lo que se dice en un momento (`Voz`, audio/voz.ts), tramo a tramo. Cada tramo suena con su grabación
// si la tiene (`audio`, su clave) y, si no, con la voz del navegador (speech.ts). Las grabaciones viven en el bucket
// `audios` (audio/voces.ts): el manifiesto del storyboard dice su versión y con eso se arma su dirección. Se buscan
// por su clave, nunca por el texto: cambiar lo que se ve no las pierde. Las genera y las sube
// scripts/generate_audio.py a partir de los JSON del storyboard.
//
// Cada grabación se baja una vez y se queda en memoria mientras dura el storyboard; la app instalada la guarda además
// en el aparato (la regla de las voces en nuxt.config), así que volver a jugar no gasta datos. El marco baja las de
// cada escena al prepararla (`prepararVoces`); una que todavía no está se pide al sonar.
// ─────────────────────────────────────────────────────────────────────────────

// Los manifiestos, uno por storyboard: se cargan al abrirlo, no van todos en el código del runner.
const manifiestos = import.meta.glob<ManifiestoVoces>('../../../content/storyboards/*/*/audio.manifest.json', { import: 'default' })

/** El manifiesto de voces de un storyboard, por su eje y su slug; null si todavía no tiene grabaciones. */
export function cargarManifiesto(category: string, slug: string): Promise<ManifiestoVoces | null> {
  const cargar = manifiestos[`../../../content/storyboards/${category}/${slug}/audio.manifest.json`]
  return cargar ? cargar().catch(() => null) : Promise.resolve(null)
}

export interface NarrationContext {
  /** La clave del storyboard (`key`): su carpeta en el bucket. */
  storyboard: string
  locale: string
  /** La dirección de Supabase (sin ella, no hay grabaciones: suena la voz del navegador). */
  supabaseUrl: string
  /** Su manifiesto de voces, cuando ya cargó. */
  manifiesto: ManifiestoVoces | null
}

/** La grabación de una clave en el storyboard y el idioma de `ctx`, si existe. */
export function resolveNarration(ctx: NarrationContext, audio: string): string | undefined {
  return urlDeVoz(ctx.supabaseUrl, ctx.storyboard, ctx.locale, audio, ctx.manifiesto)
}

// Cada grabación bajada, como un archivo en memoria (su dirección local): se pide una vez. Una que falla se olvida
// para volver a pedirla la próxima vez.
const bajadas = new Map<string, Promise<string | null>>()

function bajar(url: string): Promise<string | null> {
  let lista = bajadas.get(url)
  if (!lista) {
    lista = fetch(url)
      .then(respuesta => (respuesta.ok ? respuesta.blob() : Promise.reject(new Error(String(respuesta.status)))))
      .then(blob => URL.createObjectURL(blob))
      .catch(() => {
        bajadas.delete(url)
        return null
      })
    bajadas.set(url, lista)
  }
  return lista
}

/** Baja de antemano las grabaciones de unas claves (las de una escena). Con el sonido apagado no baja nada. */
export function prepararVoces(ctx: NarrationContext, claves: string[]): void {
  if (muted.value || typeof fetch === 'undefined') return
  for (const clave of claves) {
    const url = resolveNarration(ctx, clave)
    if (url) void bajar(url)
  }
}

// Lo que se espera a una grabación que todavía no llegó: después, suena la voz del navegador.
const ESPERA_VOZ = 2500

function aTiempo<T>(trabajo: Promise<T>, ms: number): Promise<T | null> {
  return Promise.race([trabajo, new Promise<null>(resolve => setTimeout(() => resolve(null), ms))])
}

/* ── Single shared <audio> player (a new clip replaces the previous one) ─────── */

let el: HTMLAudioElement | null = null
let activeOnState: ((speaking: boolean) => void) | null = null
let activeResolve: (() => void) | null = null
let isPlaying = false

function notify(speaking: boolean) {
  isPlaying = speaking
  const cb = activeOnState
  const settle = activeResolve
  if (!speaking) {
    activeOnState = null
    activeResolve = null
  }
  cb?.(speaking)
  if (!speaking) settle?.()
}

function ensureEl(): HTMLAudioElement | null {
  if (typeof window === 'undefined' || typeof Audio === 'undefined') return null
  if (!el) {
    el = new Audio()
    el.addEventListener('ended', () => notify(false))
    el.addEventListener('error', () => notify(false))
  }
  return el
}

function playFile(url: string, onState?: (speaking: boolean) => void): Promise<void> {
  const a = ensureEl()
  if (!a) {
    onState?.(false)
    return Promise.resolve()
  }
  // Detach the previous clip's callback BEFORE pausing so its stop doesn't
  // clobber the new line's "speaking" state — but its PROMISE does resolve:
  // a replaced clip never strands its awaiter.
  const settlePrev = activeResolve
  activeOnState = null
  activeResolve = null
  a.pause()
  settlePrev?.()
  a.src = url
  a.currentTime = 0
  return new Promise((resolve) => {
    activeOnState = onState ?? null
    activeResolve = resolve
    isPlaying = true
    onState?.(true)
    void a.play().catch(() => notify(false))
  })
}

/* ── Public API ───────────────────────────────────────────────────────────── */

// Cada narración nueva o `cancelNarration()` corta la que sonaba, también entre dos de sus tramos.
let turno = 0

/** Un tramo: su grabación si existe y llega a tiempo; si no, la voz del navegador. `vigente` dice si esta narración
 *  sigue siendo la actual después de esperar la grabación. */
async function sonar(ctx: NarrationContext, tramo: Voz[number], vigente: () => boolean, onState?: (speaking: boolean) => void): Promise<void> {
  const url = tramo.audio ? resolveNarration(ctx, tramo.audio) : undefined
  if (url) {
    const local = await aTiempo(bajar(url), ESPERA_VOZ)
    if (!vigente()) return
    if (local) return playFile(local, onState)
  }
  // La escena nombra una grabación que todavía no está en el manifiesto: suena la voz del navegador. En desarrollo se
  // avisa.
  else if (import.meta.dev && tramo.audio) {
    console.warn(`[narración] falta la grabación «${tramo.audio}» (${ctx.locale}) en audio.manifest.json: suena la voz del navegador (scripts/generate_audio.py)`)
  }
  return tramo.text ? speak(tramo.text, onState, ctx.locale) : Promise.resolve()
}

/** Narra lo que se dice en un momento (`Voz`), tramo a tramo, en el storyboard y el idioma de `ctx`. Corta lo
 *  que estuviera sonando.
 *
 *  CONTRATO: la promesa SIEMPRE resuelve (nunca rechaza) — al terminar el último tramo, inmediatamente con mute o
 *  sin nada que decir, al ser reemplazada por una narración nueva, o al cancelar. Se puede `await` sin timeouts de
 *  seguridad. `onState` dice si está sonando (para las animaciones): verdadero al empezar, falso al terminar. */
export async function narrate(ctx: NarrationContext, voz: Voz, onState?: (speaking: boolean) => void): Promise<void> {
  const mio = ++turno
  if (muted.value || !voz.length) {
    onState?.(false)
    return
  }
  for (const tramo of voz) {
    if (mio !== turno || muted.value) break
    await sonar(ctx, tramo, () => mio === turno && !muted.value, speaking => onState?.(speaking && mio === turno))
  }
  if (mio === turno) onState?.(false)
}

/** Stop any narration — pre-recorded or synthesized. Resolves pending promises. */
export function cancelNarration() {
  turno += 1
  if (el) {
    el.pause()
    try {
      el.currentTime = 0
    }
    catch {
      // some browsers throw resetting an unloaded element — ignore
    }
  }
  notify(false)
  cancelSpeech()
}

/** Whether narration is still sounding. (Consulta puntual de estado; para
 *  ESPERAR el fin, usar la promesa que devuelve `narrate()`.) */
export function narrationActive(): boolean {
  return isPlaying || speechActive()
}

/* ── Scene-facing narrator (provided by the runner shell, see useNarrator) ──── */

export type SceneNarrate = (voz: Voz, onState?: (speaking: boolean) => void) => Promise<void>
export const NARRATOR_KEY: InjectionKey<SceneNarrate> = Symbol('playhub:narrate')
