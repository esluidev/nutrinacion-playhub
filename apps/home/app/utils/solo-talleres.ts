// Mientras la app del hogar solo sirve para unirse a talleres (`soloTalleres` en nuxt.config; Luis, 2026-11-30), sus
// únicas páginas son escribir el código del taller (`/code`, la dirección que sale bajo el QR) y unirse con él
// (`/code/<código>`, adonde lleva el QR). Cualquier otra lleva a escribir el código: no hay una página que diga que la
// app no está lista. Sin Vue, con sus pruebas (tests/soloTalleres.test.ts).

export const PAGINA_DEL_CODIGO = '/code'

/** Adónde lleva una ruta mientras la app solo sirve para unirse a talleres: null si se queda donde está. */
export function destinoSoloTalleres(ruta: string): string | null {
  return ruta === PAGINA_DEL_CODIGO || ruta.startsWith(`${PAGINA_DEL_CODIGO}/`) ? null : PAGINA_DEL_CODIGO
}
