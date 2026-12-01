import type { UiTone } from '@playhub/ui/app/utils/ui-tones'
import type { JornadaFila } from '~/composables/useJornadas'
import type { Workshop } from '~/composables/useWorkshops'
import type { JornadaResumen } from '~/utils/jornadas'
import { bandasSemana, filasDeBandas, jornadasDelDia } from '~/utils/jornadas'

// «borrador» agrupa lo que aún no ven los educadores (borrador y en revisión).
export type PlannerStatus = 'programado' | 'completado' | 'sin_realizar' | 'borrador'
// Qué se ve: todos o un estado.
export type PlannerFiltro = 'todos' | PlannerStatus

export interface PlannerWorkshop {
  id: number
  clave: string    // única en el planificador: un taller de varios días tiene una tarjeta por día
  title: string
  time: string
  educator: string
  location: string // dónde: el lugar y su espacio («Sede central · Aula 3A»)
  detalle: string  // solo el espacio («Aula 3A»): dentro de una jornada, el lugar ya es el de ella
  tone: UiTone // tono de la sesión (useWorkshops)
  fecha: string // 'YYYY-MM-DD'
  storyboard: string
  status?: PlannerStatus // sin status = programado
  statusLabel: string     // lo que dice su estado («Programado», «Hoy», «En revisión», «Borrador», «Realizado»…)
  publicado: boolean      // publicado (lo ve el educador); un borrador o uno en revisión, todavía no
  jornada: JornadaResumen | null
  programaId: number | null
  fijo: boolean    // no se arrastra: un taller de varios días (cada asignación tiene su día)
}

// Lo que cruza los días de la semana en una banda: una jornada (abre su panel) o un taller de varios días, de un grupo
// de educadores (abre su detalle). `fila` la pone filasDeBandas.
export interface BandaPlanner {
  tipo: 'jornada' | 'taller'
  id: number
  nombre: string
  detalle: string     // el lugar de la jornada, o cómo va el taller («38 de 50 agendadas»)
  desde: number
  hasta: number
  empiezaAntes: boolean
  sigueDespues: boolean
  fila: number
}

// «Todos», un grupo («g:3») o un educador («e:7»): de quién se ven los talleres.
export type PlannerQuien = 'todos' | `g:${number}` | `e:${number}`

function getMondayOfWeek(date: Date): Date {
  const d = new Date(date)
  const day = d.getDay()
  const diff = d.getDate() - day + (day === 0 ? -6 : 1)
  d.setDate(diff)
  d.setHours(0, 0, 0, 0)
  return d
}

// El planificador: otra VISTA de los talleres reales y de sus jornadas (decisión 011): en la
// semana, una banda por jornada sobre sus días; en el mes, una marca en cada día. Las jornadas se
// crean en su sección (tarea 023); desde su banda se abre su panel para editarla o borrarla.

export function usePlanner() {
  const { locale } = useT()

  const weekOffset = useState('planner-weekOffset', () => 0)
  const activeView = useState<'kanban' | 'calendar'>('planner-activeView', () => 'kanban')
  const statusFilter = useState<PlannerFiltro>('planner-statusFilter', () => 'todos')
  // El programa que se ve (tarea 021): todos, uno o los talleres sin programa. Es un filtro, no una
  // banda: un programa dura meses y taparía el mes entero.
  const programaFilter = useState<'todos' | 'ninguno' | number>('planner-programaFilter', () => 'todos')

  // De quién se ven (tarea 028): todos, los de un grupo o los de un educador. Así se sabe quién está dónde y a qué hora.
  const quienFilter = useState<PlannerQuien>('planner-quienFilter', () => 'todos')
  const { t } = useT()
  const { getGroupMembers } = useEducators()
  const educadoresDelFiltro = computed<Set<number> | null>(() => {
    const q = quienFilter.value
    if (q === 'todos') return null
    const id = Number(q.slice(2))
    return new Set(q.startsWith('g:') ? getGroupMembers(id).map(m => m.id) : [id])
  })

  // Los cancelados y los archivados no se planifican. Un taller de un día es una tarjeta, como siempre; uno de varios
  // días (encargado a un grupo), una por cada día que tiene asignaciones agendadas, con cuántas son y dónde. Al filtrar
  // por un grupo o un educador, solo sus asignaciones.
  const { workshops: talleres, updateFecha, refresh: refreshWorkshops } = useWorkshops()
  function tarjetas(w: Workshop, filtro: Set<number> | null): PlannerWorkshop[] {
    const base: PlannerWorkshop = {
      id: w.id,
      clave: String(w.id),
      title: w.title,
      time: w.time,
      educator: w.educator,
      location: w.location,
      detalle: w.editable.espacio,
      tone: w.tone,
      fecha: w.date,
      storyboard: w.storyboard,
      status: w.status === 'programado' ? undefined : w.status === 'revision' ? 'borrador' : (w.status as PlannerStatus),
      statusLabel: w.statusLabel,
      publicado: w.status !== 'borrador' && w.status !== 'revision',
      jornada: w.jornada,
      programaId: w.programa?.id ?? null,
      fijo: false,
    }
    const unDia = !w.date || w.date === w.dateEnd
    const asignados = filtro ? w.asignados.filter(a => filtro.has(a.id)) : w.asignados
    if (filtro && !asignados.length) return []
    if (unDia && !filtro) return [base]
    const porDia = new Map<string, typeof asignados>()
    for (const a of asignados) {
      const fecha = a.fecha ?? (unDia ? w.date : '')
      if (!fecha) continue
      porDia.set(fecha, [...(porDia.get(fecha) ?? []), a])
    }
    return [...porDia].map(([fecha, lista]) => {
      const igual = <T>(xs: T[]) => (xs.every(x => x === xs[0]) ? xs[0] : undefined)
      const lugares = new Set(lista.map(a => a.lugar).filter(Boolean))
      return {
        ...base,
        clave: `${w.id}-${fecha}`,
        fecha,
        time: igual(lista.map(a => (a.horaInicio && a.horaFin ? `${a.horaInicio} - ${a.horaFin}` : ''))) ?? '',
        educator: lista.length === 1 ? lista[0]!.nombre : tCount(t, 'planner.asignaciones', lista.length),
        location: igual(lista.map(a => a.lugar)) || (lugares.size > 1 ? tCount(t, 'workshops.enLugares', lugares.size) : w.location),
        fijo: !unDia,
      }
    })
  }
  const workshops = computed<PlannerWorkshop[]>(() =>
    talleres.value
      .filter(w => w.status !== 'cancelado' && w.status !== 'archivado')
      .flatMap(w => tarjetas(w, educadoresDelFiltro.value)))

  // Los talleres de varios días, para su banda: su nombre y cómo van sus asignaciones.
  const talleresDeVariosDias = computed(() => talleres.value
    .filter(w => w.status !== 'cancelado' && w.status !== 'archivado' && w.date && w.dateEnd && w.dateEnd !== w.date)
    .filter(w => !educadoresDelFiltro.value || w.asignados.some(a => educadoresDelFiltro.value!.has(a.id)))
    .map(w => ({
      id: w.id,
      nombre: [w.title, w.grupos.map(g => g.nombre).join(', ')].filter(Boolean).join(' · '),
      detalle: t('assignments.scheduledOf', { n: w.avance.agendadas, total: w.avance.total }),
      fecha_inicio: w.date,
      fecha_fin: w.dateEnd,
      programaId: w.programa?.id ?? null,
    })))

  // ── Jornadas de la organización: la lista compartida (useJornadas), al día como las demás ──
  const { jornadas: todasLasJornadas, refresh: refreshJornadas, actualizar, eliminar } = useJornadas()
  // Las jornadas del programa elegido (todas, sin filtro).
  const jornadas = computed<JornadaFila[]>(() => todasLasJornadas.value.filter((j) => {
    const p = programaFilter.value
    return p === 'todos' || (p === 'ninguno' ? j.programa_id === null : j.programa_id === p)
  }))

  function getJornada(id: number) {
    return jornadas.value.find(j => j.id === id) ?? null
  }

  const today = new Date()
  const todayStr = isoLocal(today)
  const baseMonday = getMondayOfWeek(today)

  // Mes visible en la vista calendario. El toolbar navega semanas o meses según la vista,
  // como en el rediseño: un solo control de rango arriba, no dos.
  const monthAnchor = useState('planner-monthAnchor', () => ({ y: today.getFullYear(), m: today.getMonth() }))

  const currentMonday = computed(() => {
    const d = new Date(baseMonday)
    d.setDate(d.getDate() + weekOffset.value * 7)
    return d
  })

  function matchesFilter(ws: PlannerWorkshop) {
    // (De quién: ya filtrado al armar las tarjetas.)
    const p = programaFilter.value
    if (p !== 'todos' && (p === 'ninguno' ? ws.programaId !== null : ws.programaId !== p)) return false
    if (statusFilter.value === 'todos') return true
    return (ws.status ?? 'programado') === statusFilter.value
  }

  const visibleWorkshops = computed(() => workshops.value.filter(matchesFilter))

  const idioma = computed(() => (locale.value === 'en' ? 'en-US' : 'es-ES'))
  const nombreDia = (d: Date, forma: 'short' | 'long') => {
    const s = d.toLocaleDateString(idioma.value, { weekday: forma })
    return s.charAt(0).toUpperCase() + s.slice(1)
  }

  const weekDays = computed(() => {
    return Array.from({ length: 7 }, (_, i) => {
      const d = new Date(currentMonday.value)
      d.setDate(d.getDate() + i)
      const fecha = isoLocal(d)
      const dayWorkshops = visibleWorkshops.value.filter(ws => ws.fecha === fecha)

      return {
        key: fecha,
        shortName: nombreDia(d, 'short').replace('.', ''),
        fullName: nombreDia(d, 'long'),
        date: d.getDate(),
        fecha,
        isToday: fecha === todayStr,
        workshops: dayWorkshops,
      }
    })
  })

  // Las bandas de la semana: por jornada y por taller de varios días, las columnas que abarca (utils/jornadas). Las que
  // se cruzan van en filas distintas.
  const weekBands = computed<BandaPlanner[]>(() => {
    const lunes = isoLocal(currentMonday.value)
    const p = programaFilter.value
    const delPrograma = (id: number | null) => p === 'todos' || (p === 'ninguno' ? id === null : id === p)
    const deJornadas = bandasSemana(jornadas.value, lunes).map(b => ({
      tipo: 'jornada' as const, id: b.jornada.id, nombre: b.jornada.nombre, detalle: b.jornada.ubicacion,
      desde: b.desde, hasta: b.hasta, empiezaAntes: b.empiezaAntes, sigueDespues: b.sigueDespues,
    }))
    const deTalleres = bandasSemana(talleresDeVariosDias.value.filter(w => delPrograma(w.programaId)), lunes).map(b => ({
      tipo: 'taller' as const, id: b.jornada.id, nombre: b.jornada.nombre, detalle: b.jornada.detalle,
      desde: b.desde, hasta: b.hasta, empiezaAntes: b.empiezaAntes, sigueDespues: b.sigueDespues,
    }))
    return filasDeBandas([...deJornadas, ...deTalleres])
  })

  // Las jornadas de un día, para marcarlo en la vista de mes.
  function jornadasDe(fecha: string) {
    return jornadasDelDia(jornadas.value, fecha)
  }

  const weekLabel = computed(() => {
    const mon = currentMonday.value
    const sun = new Date(mon)
    sun.setDate(sun.getDate() + 6)
    const mes = (d: Date) => d.toLocaleDateString(idioma.value, { month: 'short' }).replace('.', '')
    if (mon.getMonth() === sun.getMonth()) {
      return `${mon.getDate()} – ${sun.getDate()} ${mes(mon)} ${mon.getFullYear()}`
    }
    return `${mon.getDate()} ${mes(mon)} – ${sun.getDate()} ${mes(sun)} ${sun.getFullYear()}`
  })

  const monthLabel = computed(() => {
    const s = new Date(monthAnchor.value.y, monthAnchor.value.m, 1).toLocaleDateString(idioma.value, { month: 'long', year: 'numeric' })
    return s.charAt(0).toUpperCase() + s.slice(1)
  })

  // Etiqueta del rango según la vista activa (semana ↔ mes).
  const rangeLabel = computed(() => (activeView.value === 'calendar' ? monthLabel.value : weekLabel.value))

  function navigateWeek(dir: number) {
    weekOffset.value += dir
  }

  function navigateMonth(dir: number) {
    let m = monthAnchor.value.m + dir
    let y = monthAnchor.value.y
    if (m > 11) { m = 0; y++ }
    else if (m < 0) { m = 11; y-- }
    monthAnchor.value = { y, m }
  }

  // El prev/next del toolbar mueve la unidad que se está viendo.
  function navigateRange(dir: number) {
    if (activeView.value === 'calendar') navigateMonth(dir)
    else navigateWeek(dir)
  }

  function goToToday() {
    weekOffset.value = 0
    monthAnchor.value = { y: today.getFullYear(), m: today.getMonth() }
  }

  // El drag & drop PERSISTE la fecha (optimista dentro de updateFecha). Si el día cae fuera de
  // la jornada del taller, la base lo rechaza: se avisa y el refresco lo devuelve a su día.
  async function moveWorkshop(id: number, newFecha: string) {
    const { error } = await updateFecha(id, newFecha)
    if (error) useToast().toast.error(error)
  }

  // ── Jornadas: edición y baja desde su panel (la lista y los talleres se refrescan) ───
  async function actualizarJornada(id: number, datos: Parameters<typeof actualizar>[1]) {
    const r = await actualizar(id, datos)
    if (!r.error) await refreshWorkshops()
    return r
  }

  async function eliminarJornada(id: number) {
    const r = await eliminar(id)
    if (!r.error) await refreshWorkshops()
    return r
  }

  // Los talleres (vivos) de una jornada, por fecha y hora.
  function workshopsDeJornada(id: number) {
    return workshops.value.filter(w => w.jornada?.id === id).sort((a, b) => a.fecha.localeCompare(b.fecha) || a.time.localeCompare(b.time))
  }

  return {
    weekOffset,
    activeView,
    workshops,
    visibleWorkshops,
    statusFilter,
    programaFilter,
    quienFilter,
    today,
    todayStr,
    currentMonday,
    monthAnchor,
    weekDays,
    weekBands,
    weekLabel,
    monthLabel,
    rangeLabel,
    jornadas,
    getJornada,
    jornadasDe,
    workshopsDeJornada,
    refreshJornadas,
    actualizarJornada,
    eliminarJornada,
    navigateWeek,
    navigateMonth,
    navigateRange,
    goToToday,
    moveWorkshop,
    formatDate: isoLocal,
  }
}
