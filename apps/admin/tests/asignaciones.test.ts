import { describe, expect, it } from 'vitest'
import { porDiaDeSusAsignaciones } from '../app/utils/asignaciones'

const textos = { asignaciones: (n: number) => `${n} asignaciones`, lugares: (n: number) => `En ${n} lugares` }
const a = (id: number, nombre: string, fecha: string | null, hora: string, lugar: string) =>
  ({ id, nombre, fecha, horaInicio: hora, horaFin: hora ? `${hora.slice(0, 2)}:30` : '', lugar })

describe('un taller en las vistas por día (tarea 028)', () => {
  it('de un solo día, tal cual', () => {
    const w = { id: 1, date: '2026-12-01', dateEnd: '2026-12-01', time: '08:00 - 08:30', location: 'Escuela A', educator: 'Ana', asignados: [] }
    expect(porDiaDeSusAsignaciones(w, textos)).toEqual([w])
  })

  it('de varios días, una vez por día con asignaciones, con lo de ese día', () => {
    const w = {
      id: 2, date: '2026-12-01', dateEnd: '2026-12-15', time: '', location: 'En 3 lugares', educator: 'Ana +2',
      asignados: [
        a(1, 'Ana', '2026-12-02', '08:00', 'Escuela A'),
        a(2, 'Beto', '2026-12-02', '08:00', 'Escuela B'),
        a(3, 'Eva', '2026-12-04', '14:00', 'Escuela C'),
        a(4, 'Dora', null, '', ''),
      ],
    }
    const dias = porDiaDeSusAsignaciones(w, textos)
    expect(dias.map(d => [d.date, d.time, d.location, d.educator])).toEqual([
      ['2026-12-02', '08:00 - 08:30', 'En 2 lugares', '2 asignaciones'],
      ['2026-12-04', '14:00 - 14:30', 'Escuela C', 'Eva'],
    ])
  })
})
