import { urlsDeLasApps } from '@playhub/ui/app/utils/urls-de-las-apps'

// La dirección de Player se pregunta a la base hasta saberla. Preguntarla una sola vez dejaba la app sin poder abrir
// ningún juego si justo al abrirla no había señal: se quedaba cargando hasta cerrarla y abrirla otra vez.

interface Fila { clave: string, valor: string | null }
export interface LecturaDeDirecciones { data: readonly Fila[] | null, error: unknown }

/** Cuánto esperar para volver a preguntar tras el fallo número `fallos`: 1 s, 2 s, 5 s y después cada 10 s. */
export function esperaDeReintento(fallos: number): number {
  return [1000, 2000, 5000][fallos - 1] ?? 10000
}

/**
 * Pregunta la dirección de Player hasta que la base responde. `alSaber` recibe la dirección, o `null` si la base
 * respondió y no la tiene. Si no responde, vuelve a preguntar tras `esperaDeReintento`; `ahora()` pregunta sin
 * esperar (al recuperar la conexión o al volver a la app). Ya sabida, no vuelve a preguntar.
 */
export function preguntarDireccionDePlayer(leer: () => PromiseLike<LecturaDeDirecciones>, alSaber: (url: string | null) => void) {
  let fallos = 0
  let sabida = false
  let preguntando = false
  let espera: ReturnType<typeof setTimeout> | undefined

  async function preguntar() {
    if (sabida || preguntando) return
    preguntando = true
    clearTimeout(espera)
    let lectura: LecturaDeDirecciones
    try {
      lectura = await leer()
    }
    catch (error) {
      lectura = { data: null, error }
    }
    preguntando = false
    if (lectura.error || !lectura.data) {
      fallos += 1
      espera = setTimeout(preguntar, esperaDeReintento(fallos))
      return
    }
    sabida = true
    alSaber(urlsDeLasApps(lectura.data).player ?? null)
  }

  void preguntar()
  return { ahora: () => { void preguntar() } }
}
