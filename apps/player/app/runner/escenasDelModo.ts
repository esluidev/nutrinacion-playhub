import type { RunnerMode } from '@playhub/ui/app/utils/runner-contract'
import type { TemplateName } from './types'

/**
 * Las escenas del taller en grupo, por su plantilla: la Bienvenida (Anuncio), la pausa de agua (Beber), el repaso
 * (Repasar) y la Despedida (Resumen). En casa no salen (Luis, 2026-11-29): el taller y el hogar usan el mismo
 * contenido, y el modo casa se queda con las escenas del tema. Una escena con su `scene.vue` (sin plantilla) siempre sale.
 */
export const PLANTILLAS_DEL_TALLER: ReadonlySet<TemplateName> = new Set(['anuncio', 'beber', 'repasar', 'resumen'])

const delTaller = (scene: { json: { template?: TemplateName } }) => Boolean(scene.json.template && PLANTILLAS_DEL_TALLER.has(scene.json.template))

/**
 * Las escenas que se juegan en un modo, en su orden: en casa, sin las del taller en grupo; en los demás, todas. Si un
 * storyboard no tuviera más que esas, en casa salen todas: nunca queda vacío.
 */
export function escenasDelModo<T extends { json: { template?: TemplateName } }>(scenes: readonly T[], mode: RunnerMode): T[] {
  if (mode !== 'home') return [...scenes]
  const delTema = scenes.filter(scene => !delTaller(scene))
  return delTema.length ? delTema : [...scenes]
}
