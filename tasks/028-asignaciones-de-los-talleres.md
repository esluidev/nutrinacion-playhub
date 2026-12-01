---
id: 028
estado: finalizada
prioridad: alta
creada: 2026-11-29
---
# Asignaciones de los talleres y talleres para un grupo

## Objetivo

Que cada taller diga quién lo da, dónde y a qué hora, y que una organización pueda encargar un taller a un grupo de 50 educadores sin asignar a cada uno a mano.

Hoy, asignar un grupo mete a todos sus miembros en la misma cita (un lugar, una hora y un QR), y no se sabe quién está dónde ni a qué hora. Análisis y conversación: hallazgos A2 y «Grupos de educadores» de la [tarea 026](026-hallazgos-de-la-revision-general.md). El rumbo lo aprobó Luis el 2026-11-29.

## Alcance

Acordado con Luis el 2026-11-29:

- **`workshops` sigue siendo el taller** y la tabla principal de la programación: qué se da (storyboard, título, idioma, modalidad), a qué pertenece (programa o jornada), su plazo (`fecha_inicio` y `fecha_fin`, que sustituyen a `fecha`; un día es una fecha fija) y, opcionalmente, el grupo de educadores al que se encarga (`educador_grupo_id`).
- **Lo fijado para todos:** las columnas `hora_inicio`, `hora_fin`, `lugar_id`, `espacio`, `grupo_audiencia_id` y `asistentes_estimados` de `workshops` valen para todas sus asignaciones. Las vacías las pone cada asignación.
- **`workshop_educadores` se renombra a `workshop_asignaciones`.** Cada asignación es independiente: un solo educador, su lugar y su horario (`fecha`, `hora_inicio`, `hora_fin`, `lugar_id`, `espacio`, `grupo_audiencia_id`, `asistentes_estimados`). Pierde `educador_grupo_id` y el unique `(workshop_id, educador_id)`, porque un educador puede tener varias (pediatría, dos clínicas).
- **El QR y el cierre cuelgan de la asignación:** `workshop_conexiones.workshop_asignacion_id` y `workshop_feedback.workshop_asignacion_id`. El historial anota también la asignación.
- **Taller para un grupo:** sus miembros activos reciben su asignación al encargarlo; quien entra después también la recibe, y quien sale pierde las que no había agendado. Cada educador agenda la suya en Educators («Por agendar»), y el admin puede agendar por él.
- **Reglas:**
  - una asignación está agendada con fecha, hora, lugar y audiencia; solo así se inicia;
  - su fecha cae en el plazo;
  - un educador no tiene dos asignaciones que se crucen en hora;
  - publicar pide el plazo y al menos una asignación.
- **Audiencia y esperados:** se quita el 25 por defecto de «Nuevo Taller».
- **Abiertos:** cada turno es una asignación con su total, y el reporte los suma.
- **Admin:**
  - el taller del grupo es una fila con su avance;
  - el planificador lo pinta como una banda y una tarjeta por día;
  - su ficha lista las asignaciones, con «Agendar por él»;
  - el planificador y Talleres filtran por educador y por grupo.

Queda fuera: que conste un segundo educador acompañante en la misma asignación, y los recordatorios a quien no ha agendado.

## Criterios de aceptación

- [x] La migración `0022` convierte la base local sin reset: cada taller pasa a tener un plazo de un día y cada educador asignado, una asignación con los datos del taller; las conexiones y los cierres pasan a su asignación.
- [x] Un taller normal se ve como antes en Admin y Educators: los dos ya dados, con su asignación, su cierre y sus dispositivos. Crear, publicar y dar uno nuevo lo cubren las pruebas de la base y el mismo camino del taller de grupo.
- [x] Un taller encargado a un grupo crea una asignación por miembro activo, y cada educador la agenda en Educators dentro del plazo.
- [x] Un educador no puede tener dos asignaciones que se crucen en hora (lo rechaza la base).
- [x] Cada asignación tiene su QR y su cierre (pruebas 07 y 10, y el taller migrado con sus dispositivos). Unirse con el código desde el hogar: **no ejecutado** en el navegador; las funciones de la conexión siguen yendo por el código.
- [x] El reporte cuenta una fila por asignación, suma los turnos de un taller abierto y dice cuántas están sin agendar (prueba 10).
- [x] Admin: el taller del grupo sale como una sola fila con su avance; el planificador lo pinta con su banda y una tarjeta por día; la ficha lista las asignaciones.
- [x] Pruebas pgTAP al día y `./scripts/verify.sh` en verde.

## Plan

### Leer

`supabase/migrations/0004`–`0021`, `docs/backend.md`, `apps/admin/AGENTS.md`, `apps/educators/AGENTS.md`, `docs/runner.md` (la conexión).

### Tocar

- **Base:** `supabase/migrations/0022_asignaciones_de_los_talleres.sql`, `supabase/tests/database/*`, `supabase/seed.sql`, `scripts/generar-seed.py`, `supabase/database.types.ts`.
- **Admin:** `useWorkshops`, `useWorkshopWizard`, las secciones del taller, la lista, el planificador, las jornadas, los programas, el reporte, los educadores y los grupos, `i18n`.
- **Educators:** `useTalleres`, `utils/talleres.ts`, la lista, el taller, «Por agendar», los fixtures y el `i18n`.
- **Documentación:** `docs/backend.md`, `docs/glossary.md` y los `AGENTS.md` de Admin y Educators.

### Verificar

- `supabase test db` con la `0022` aplicada en local; antes, la migración en una transacción que se deshace.
- `./scripts/verify.sh`.
- Navegador: un taller normal, un taller de grupo, agendar en Educators y unirse con el código.

## Pasos

- [x] Migración `0022` y pruebas.
- [x] Admin.
- [x] Educators.
- [x] Documentación (`docs/backend.md`, `docs/glossary.md`, `AGENTS.md` de Admin y Educators) y `./scripts/verify.sh`.
- [x] Navegador: los talleres de antes, uno de un grupo, agendar en Admin y en Educators. Unirse con el código: **no ejecutado**.

## Pendientes y siguiente paso

**Cerrada el 2026-12-01.** Lo de abajo quedó sin hacer en esta tarea; si todavía hace falta, va en una tarea nueva.

- **Sin probar en el navegador:** ejecutar un taller y unirse con el código. Lo cubren las pruebas 07 y 10 de la base; probarlo aquí habría dejado un taller empezado que ya no se borra.
- **QA de Luis:** un grupo de muchos educadores y el caso de pediatría (agregar asignaciones desde Admin a un mismo educador).
- **Seed:** regenerado, pero no ejecutado sobre una base vacía. Se prueba con el próximo `supabase db reset` que Luis autorice.
- Fuera de alcance, sin cambios:
  - un segundo educador que acompaña en la misma asignación;
  - recordatorios a quien no ha agendado;
  - que un educador cree lugares;
  - dos secciones de una escuela con la misma audiencia cuentan como una clase (ya pasaba).

## Log

- 2026-11-29 — Navegador con la sesión de Luis en Admin (:3000) y Educators (:3002), con datos QA creados y borrados desde Admin: el grupo «QA Parvularia 4» (solo Luis) y el taller «QA El huevo para el grupo» (del 30 nov al 6 dic, audiencia fija). No se pudo crear una segunda educadora QA en la base (el permiso de escribir en la base lo negó el modo automático).
  - **Aprobado:**
    - la lista con «Quién», y el taller migrado con su asignación, su cierre y 3 dispositivos con 80 min de media;
    - «Nuevo Taller» con un grupo: Desde–Hasta y «Lo elige cada educador»;
    - en la base, la asignación nace sin día, hora ni lugar y con la audiencia fijada;
    - el detalle con «Asignaciones», «Por agendar» en coral, «Agendar» por él (a las 10:00) y la papelera de la única de un taller publicado, que explica por qué no;
    - el planificador, con la banda y la tarjeta del martes;
    - Educators: «Por agendar» con «hasta 6 dic», la ficha con «Agendar», el formulario sin la audiencia fijada y con el último lugar puesto, agendar, el aviso de cruce, «Agendar Otra» y «Quitar».
  - **Corregido** con lo que se vio:
    - el plazo en la lista desbordaba la columna (ahora, el formato corto de las jornadas);
    - «Quitar» no salía en una asignación pedida de más y aún por agendar;
    - el estado de un taller con plazo decía «lo dan ese día»;
    - la cabecera de la ficha en Educators decía «Del plazo: ….».
  - Después: Admin 127 y Educators 70 pruebas, `check-ui` y `check-context`: **aprobado**.
  - La base quedó como estaba: 2 talleres y 2 asignaciones, sin nada QA.
- 2026-11-29 — Admin y Educators adaptados.
  - **Admin:**
    - `useWorkshops` con plazo, grupo, avance, lo fijado y las asignaciones, y agendar, agregar y quitar;
    - en el asistente, un grupo por taller, Desde–Hasta y lo opcional en un taller de grupo (selectores con `libre`); sin el 25 por defecto;
    - en el detalle, el panel «Asignaciones» con `AsignacionDialog`;
    - en la lista, el plazo, el grupo con su avance y «Quién»;
    - en el planificador, las bandas de los talleres de varios días, una tarjeta por día y «Quién»;
    - en las fichas de jornada y programa, `porDiaDeSusAsignaciones`;
    - en la ficha del grupo, sus talleres;
    - el reporte por asignación, con «sin agendar»;
    - lugares y audiencias, contados también por sus asignaciones;
    - «Faltan N reportes» (A2).
  - **Educators:**
    - asignación por `p_asignacion_id`;
    - «Por agendar» en «Mis talleres»;
    - en la ficha, `AgendarTaller` (con `?agendar=1`), «Reagendar», «Agendar Otra» y «Quitar».
  - **Verificación:**
    - `./scripts/verify.sh`: **aprobado** (contexto, UI Kit, las cuatro apps con typecheck, pruebas y build; Admin 127, Player 264, Educators 70 y hogar 34 pruebas; `supabase test db` 10 archivos);
    - después de la documentación, `check-context` y `check-ui`: **aprobado**;
    - navegador: Admin (:3000) y Educators (:3002) compilan sin aviso de Nuxt; las pantallas con sesión, **no ejecutado**.
- 2026-11-29 — Base hecha:
  - `0022_asignaciones_de_los_talleres.sql`;
  - pruebas 01–07 adaptadas y nueva `10_asignaciones_y_grupos.test.sql` (34 comprobaciones);
  - `scripts/generar-seed.py` y `supabase/seed.sql` regenerados.
  - Antes de aplicarla, se ensayó en transacciones que se deshacen sobre la base de Luis, con las diez pruebas en verde.
  - Con su permiso, `supabase migration up --local` (0022 aplicada; 2 asignaciones y 2 conexiones migradas), `npm run db:types` y `supabase test db`: **aprobado**, 10 archivos y 526 comprobaciones.
  - Seed nuevo **no ejecutado** sobre una base vacía: choca con los datos reales de Luis y solo se prueba con un reset.
  - De paso queda resuelto el A1 de la tarea 026: lo empezado ya no cambia de fecha.
- 2026-11-29 — Luis aprueba el modelo tras cuatro versiones: `workshops` es el taller; `workshop_educadores` pasa a `workshop_asignaciones`, con un solo educador, su lugar y su horario; sin tabla padre nueva. Base local: migración `0021`, 1 organización, 2 talleres, 2 asignaciones, 2 cierres y 2 conexiones.
- 2026-12-01 07:50 — Finalizada por Luis («finalices todas las tareas abiertas»): las apps están en producción y lo que viene son correcciones, ajustes o mejoras, en tareas nuevas. Estado anterior: `revision`. Lo que quedaba en «Pendientes y siguiente paso» no se hizo aquí.
