import datos from '~/fixtures/talleres.json'
import { sesionNoValida, useSupabaseClient } from '~/utils/supabase'
import { cierreDesdeBase, conLosDeHoy, diaRelativo, tallerDesdeBase, tallerDesdeFixture } from '~/utils/talleres'
import type { Cierre, CierreBase, GuiaTaller, Taller, WorkshopBase, WorkshopFixture } from '~/utils/talleres'

// Talleres del educador en todas sus organizaciones (educador_workshops): cada uno es una asignación suya (0022, tarea
// 028), con la guía (educador_guia, en el idioma del workshop), su ejecución (educador_iniciar y educador_terminar,
// con los eventos del runner), el feedback (educador_guardar_feedback) y, en un taller de un grupo, agendarla
// (educador_agendar, con los lugares y las audiencias de educador_lugares_y_audiencias), pedir otra
// (educador_agendar_otra) o quitar la que sobra (educador_quitar_asignacion). Las filas de la base pasan a `Taller`
// con tallerDesdeBase (utils/talleres.ts, con tests).
// En modo demo (sin Supabase) son los datos de fixtures/, con las fechas (también las de la
// jornada) relativas a hoy; los cierres se guardan en este dispositivo y la guía sale de
// fixtures/guia-<slug>.json.

const CIERRES_DEMO = 'playhub-educadores-cierres'

const guiasDemo = import.meta.glob<{ escenas: GuiaTaller }>('~/fixtures/guia-*.json', { eager: true, import: 'default' })

function talleresDemo(cierres: Record<string, Cierre>): Taller[] {
  return (datos.talleres as unknown as WorkshopFixture[]).map((w) => {
    const taller = tallerDesdeFixture(w)
    return cierres[taller.id] ? { ...taller, cierre: cierres[taller.id] } : taller
  })
}

// Cuándo se leyeron por última vez: al volver a la pestaña o a la ventana se vuelven a pedir si tienen más de unos
// segundos (varias piezas de la misma página usan la misma lista y cada una recibe el aviso).
const FRESCO_MS = 5_000
let leidosEn = 0

export function useTalleres() {
  const { dentro, demo, caducada } = useSesion()
  const talleres = useState<Taller[]>('talleres', () => [])
  // Ya cargados alguna vez, cargando ahora y si la última carga falló.
  const carga = useState('talleres-carga', () => ({ lista: false, cargando: false, error: false }))
  // La guía de cada workshop, una vez pedida.
  const guias = useState<Record<string, GuiaTaller>>('guias', () => ({}))
  const cierresDemo = useState<Record<string, Cierre>>('cierres', () => {
    if (!import.meta.client) return {}
    try { return JSON.parse(localStorage.getItem(CIERRES_DEMO) ?? '{}') }
    catch { return {} }
  })

  /** Pide sus workshops a la base (o los de prueba). La primera vez la lanza el propio composable. */
  async function cargar() {
    if (!dentro.value || carga.value.cargando) return
    carga.value = { ...carga.value, cargando: true }
    if (demo) {
      talleres.value = talleresDemo(cierresDemo.value)
      carga.value = { lista: true, cargando: false, error: false }
      return
    }
    const { data, error } = await useSupabaseClient().rpc('educador_workshops')
    if (sesionNoValida(error)) return caducada()
    if (error) {
      carga.value = { ...carga.value, cargando: false, error: true }
      return
    }
    talleres.value = ((data ?? []) as unknown as WorkshopBase[]).map(tallerDesdeBase)
    carga.value = { lista: true, cargando: false, error: false }
    leidosEn = Date.now()
  }

  if (import.meta.client && !carga.value.lista && !carga.value.cargando && !carga.value.error) void cargar()
  // Al volver a la pestaña o a la ventana, otra vez y sin tapar lo que se ve: así aparece lo que Admin asignó, movió o
  // canceló mientras tanto (como al volver a «Mis talleres»).
  useAlVolver(() => {
    if (carga.value.lista && !carga.value.cargando && Date.now() - leidosEn > FRESCO_MS) void cargar()
  })

  /**
   * Solo los talleres de hoy otra vez (unos pocos KB; `educador_workshops` con la fecha de hoy): «Mis talleres» los pide
   * cada minuto mientras está a la vista, para que la agenda abierta muestre lo que Admin canceló, movió o asignó para
   * hoy. Si alguno dejó de ser de hoy, pide la lista entera para verlo donde quedó.
   */
  async function actualizarHoy() {
    if (demo || !dentro.value || !carga.value.lista || carga.value.cargando) return
    const hoy = diaRelativo(0)
    const { data, error } = await useSupabaseClient().rpc('educador_workshops', { p_desde: hoy, p_hasta: hoy })
    if (sesionNoValida(error)) return caducada()
    // Si mientras tanto empezó a leerse la lista entera, manda esa.
    if (error || carga.value.cargando) return
    const { lista, seFueron } = conLosDeHoy(talleres.value, ((data ?? []) as unknown as WorkshopBase[]).map(tallerDesdeBase), hoy)
    talleres.value = lista
    if (seFueron) void cargar()
  }

  /** La primera carga, sin datos todavía: las vistas muestran que esperan en vez de «sin talleres». */
  const cargando = computed(() => !carga.value.lista && !carga.value.error)
  const error = computed(() => carga.value.error)

  function taller(id: string): Taller | undefined {
    return talleres.value.find(t => t.id === id)
  }

  /** Guarda (o corrige) el feedback del taller. Devuelve false si no se pudo. */
  async function guardarCierre(id: string, cierre: Cierre): Promise<boolean> {
    let guardado = cierre
    if (demo) {
      cierresDemo.value = { ...cierresDemo.value, [id]: cierre }
      try { localStorage.setItem(CIERRES_DEMO, JSON.stringify(cierresDemo.value)) }
      catch { /* sin almacenamiento */ }
    }
    else {
      if (!dentro.value) return false
      const { data, error } = await useSupabaseClient().rpc('educador_guardar_feedback', { p_asignacion_id: Number(id), p_feedback: { ...cierre } })
      if (sesionNoValida(error)) {
        await caducada()
        return false
      }
      if (error || !data) return false
      guardado = cierreDesdeBase(data as unknown as CierreBase)
    }
    talleres.value = talleres.value.map(t => (t.id === id ? { ...t, cierre: guardado } : t))
    return true
  }

  /** La guía del storyboard del taller, por carpeta de escena: la muestra la ficha y la da Educators al runner. */
  async function guia(t: Taller): Promise<GuiaTaller | null> {
    if (t.id in guias.value) return guias.value[t.id]!
    // En demo, un storyboard sin su fixture de guía no tiene guía (no es un error).
    if (demo) return Object.entries(guiasDemo).find(([ruta]) => ruta.endsWith(`/guia-${t.storyboard.slug}.json`))?.[1].escenas ?? {}
    if (!dentro.value) return null
    const { data, error } = await useSupabaseClient().rpc('educador_guia', { p_asignacion_id: Number(t.id) })
    if (sesionNoValida(error)) {
      await caducada()
      return null
    }
    // Sin guía, el runner funciona igual: su panel «Guía» queda vacío.
    if (error || !data) return null
    const escenas = data as unknown as GuiaTaller
    guias.value = { ...guias.value, [t.id]: escenas }
    return escenas
  }

  /** El runner dijo «listo»: empieza la ejecución real y abre la conexión del taller (tarea 013), cuyo código y llave
   *  se le pasan al runner para que otros dispositivos se unan. Solo si el workshop está publicado; si no, null. */
  async function iniciar(id: string): Promise<{ codigo: string, llave: string } | null> {
    if (demo || !dentro.value || taller(id)?.estadoWorkshop !== 'publicado') return null
    const { data, error } = await useSupabaseClient().rpc('educador_iniciar', { p_asignacion_id: Number(id) })
    if (sesionNoValida(error)) await caducada()
    const conexion = data as unknown as { codigo?: string, llave?: string } | null
    return !error && conexion?.codigo && conexion.llave ? { codigo: conexion.codigo, llave: conexion.llave } : null
  }

  /** El runner dijo «terminado» (vale también si el workshop ya se finalizó mientras tanto). */
  async function terminar(id: string): Promise<boolean> {
    const t = taller(id)
    if (demo || !dentro.value || !t || t.estadoWorkshop === 'cancelado') return false
    const { error } = await useSupabaseClient().rpc('educador_terminar', { p_asignacion_id: Number(id) })
    if (sesionNoValida(error)) await caducada()
    // Al terminar, la base cierra la conexión y deja cuántos dispositivos se unieron: el cierre los muestra.
    if (!error) await cargar()
    return !error
  }

  // ── Agendar (tarea 028) ─────────────────────────────────────────────────────
  /** Los lugares y las audiencias activos de su organización, y el último lugar donde dio un taller (sale primero). */
  async function opcionesDeAgenda(id: string): Promise<OpcionesDeAgenda | null> {
    if (demo) return { lugares: [], audiencias: [], ultimoLugarId: null }
    if (!dentro.value) return null
    const { data, error } = await useSupabaseClient().rpc('educador_lugares_y_audiencias', { p_asignacion_id: Number(id) })
    if (sesionNoValida(error)) {
      await caducada()
      return null
    }
    return error || !data ? null : data as unknown as OpcionesDeAgenda
  }

  /** Agenda (o cambia) su día, su hora, su lugar, su espacio, su audiencia y los esperados. Devuelve el error de la base
   *  si no cabe (fuera del plazo, o ya tiene otro taller a esa hora), o null. */
  async function agendar(id: string, datos: DatosDeAgenda): Promise<string | null> {
    if (demo) {
      talleres.value = talleres.value.map(t => (t.id === id
        ? { ...t, fecha: datos.fecha || t.fecha, horaInicio: datos.horaInicio || t.horaInicio, porAgendar: false }
        : t))
      return null
    }
    if (!dentro.value) return ''
    const { error } = await useSupabaseClient().rpc('educador_agendar', { p_asignacion_id: Number(id), p_datos: { ...datos } })
    if (sesionNoValida(error)) {
      await caducada()
      return ''
    }
    if (error) return error.message
    await cargar()
    return null
  }

  /** Otra asignación suya en el mismo taller de su grupo (el mismo taller en dos sitios). Devuelve su id, o null. */
  async function agendarOtra(id: string): Promise<{ id: string | null, error: string | null }> {
    if (demo || !dentro.value) return { id: null, error: null }
    const { data, error } = await useSupabaseClient().rpc('educador_agendar_otra', { p_asignacion_id: Number(id) })
    if (sesionNoValida(error)) {
      await caducada()
      return { id: null, error: null }
    }
    if (error) return { id: null, error: error.message }
    await cargar()
    return { id: String(data), error: null }
  }

  /** Quita una asignación suya sin empezar, si tiene otra en el mismo taller. */
  async function quitar(id: string): Promise<string | null> {
    if (demo || !dentro.value) return null
    const { error } = await useSupabaseClient().rpc('educador_quitar_asignacion', { p_asignacion_id: Number(id) })
    if (sesionNoValida(error)) {
      await caducada()
      return ''
    }
    if (error) return error.message
    await cargar()
    return null
  }

  return {
    talleres, cargando, error, cargar, actualizarHoy, taller, guardarCierre, guia, iniciar, terminar,
    opcionesDeAgenda, agendar, agendarOtra, quitar,
  }
}

export interface OpcionesDeAgenda {
  lugares: { id: number, nombre: string, comunidad: string | null }[]
  audiencias: { id: number, nombre: string, abierto: boolean }[]
  ultimoLugarId: number | null
}

export interface DatosDeAgenda {
  fecha: string
  horaInicio: string
  lugarId: number | null
  espacio: string
  audienciaId: number | null
  asistentesEstimados: number | null
}
