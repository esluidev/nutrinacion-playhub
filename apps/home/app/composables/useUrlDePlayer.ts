import { urlEnEsteEquipo } from '@playhub/ui/app/utils/equipo-local'
import { preguntarDireccionDePlayer } from '~/utils/direccion-de-player'

// La dirección de Player, de la base (`configuraciones`), nunca fija en el código: con ella se abre el runner.
// `undefined` mientras no se sabe y `null` si la base no la tiene. Se pregunta una vez para toda la app y, si la base
// no responde (sin señal al abrirla), se sigue preguntando: cada pocos segundos, al recuperar la conexión y al volver
// a la app.
let pregunta: ReturnType<typeof preguntarDireccionDePlayer> | null = null

export function useUrlDePlayer() {
  const url = useState<string | null | undefined>('hogar-player-url', () => undefined)
  if (import.meta.client && !pregunta) {
    const supabase = useSupabaseClient()
    pregunta = preguntarDireccionDePlayer(
      () => supabase.from('configuraciones').select('clave, valor'),
      (player) => { url.value = player ? urlEnEsteEquipo(player) : null },
    )
    window.addEventListener('online', pregunta.ahora)
    document.addEventListener('visibilitychange', () => { if (!document.hidden) pregunta?.ahora() })
  }
  return url
}
