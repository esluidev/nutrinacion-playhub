// Las asignaciones de un taller (0022, tarea 028) en las vistas por día. Un taller de un solo día se pinta como
// siempre; uno de varios días (encargado a un grupo), una vez por cada día que tiene asignaciones agendadas, con la
// hora y el lugar de ese día si coinciden, o cuántas son y en cuántos lugares. Puro y con tests.

interface AsignacionDelDia { id: number, nombre: string, fecha: string | null, horaInicio: string, horaFin: string, lugar: string }
interface TallerConAsignaciones { id: number, date: string, dateEnd: string, time: string, location: string, educator: string, asignados: AsignacionDelDia[] }

export interface TextosDelDia {
  asignaciones: (n: number) => string   // «3 asignaciones»
  lugares: (n: number) => string        // «En 3 lugares»
}

/** El taller, tal cual si es de un día; si es de varios, una copia por día con asignaciones, con lo de ese día. */
export function porDiaDeSusAsignaciones<W extends TallerConAsignaciones>(w: W, textos: TextosDelDia): W[] {
  if (!w.date || !w.dateEnd || w.date === w.dateEnd) return [w]
  const porDia = new Map<string, AsignacionDelDia[]>()
  for (const a of w.asignados) {
    if (a.fecha) porDia.set(a.fecha, [...(porDia.get(a.fecha) ?? []), a])
  }
  return [...porDia]
    .sort(([x], [y]) => x.localeCompare(y))
    .map(([fecha, lista]) => {
      const igual = <T>(xs: T[]) => (xs.every(x => x === xs[0]) ? xs[0] : undefined)
      const lugares = new Set(lista.map(a => a.lugar).filter(Boolean))
      return {
        ...w,
        date: fecha,
        dateEnd: fecha,
        time: igual(lista.map(a => (a.horaInicio && a.horaFin ? `${a.horaInicio} - ${a.horaFin}` : ''))) ?? '',
        location: igual(lista.map(a => a.lugar)) || (lugares.size > 1 ? textos.lugares(lugares.size) : w.location),
        educator: lista.length === 1 ? lista[0]!.nombre : textos.asignaciones(lista.length),
      }
    })
}
