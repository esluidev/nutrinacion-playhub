---
id: 029
estado: revision
prioridad: alta
creada: 2026-12-01
---
# Un taller encargado a varios grupos de educadores

## Objetivo

Que al programar un taller se puedan elegir varios grupos de educadores, igual que ya se pueden tener varios lugares y horarios (uno por asignación). Luis, 2026-12-01: «se supone que soporta múltiples lugares, horarios pero no grupos de educadores».

En la [tarea 028](028-asignaciones-de-los-talleres.md) el grupo se guardó en el taller con un solo campo (`workshops.educador_grupo_id`), sin un motivo de producto. Con las apps en producción, se ajusta.

## Alcance

- **Base (`0029`):** `workshop_educador_grupos` (taller, grupo y organización) sustituye a `workshops.educador_grupo_id`. Lo que había pasa como su único grupo. Las reglas de 0022 se cuentan sobre todos sus grupos:
  - cada miembro activo recibe una sola asignación, aunque esté en dos grupos;
  - al quitar un grupo, salen las asignaciones sin empezar de quien no esté en otro de sus grupos; si era el último, se quedan (pasa a educadores uno a uno, como antes);
  - quien entra a un grupo recibe la suya; quien sale pierde la que no agendó, salvo que siga en otro grupo del taller;
  - un taller archivado no cambia de grupos; borrar el grupo entero no toca los talleres;
  - la baja del educador, «Agendar otra» y `educador_workshops` (`grupoEducadores`: sus grupos en ese taller) cuentan con los grupos del taller.
- **Admin:** el diálogo de educadores marca varios grupos (el pie cuenta cada educador una vez), el asistente y el detalle guardan la lista, Talleres muestra los grupos y busca y filtra por cualquiera de ellos, el planificador los nombra en la banda, la ficha del grupo encuentra sus talleres y «Duplicar» copia los grupos.
- Queda igual: elegir educadores sueltos o grupos sigue siendo una cosa u otra en el diálogo (no se mezclan). Educators no cambia de pantalla.

## Criterios de aceptación

- [x] Un taller se encarga a dos grupos y cada miembro activo recibe una sola asignación.
- [x] Quitar un grupo deja a quien sigue en el otro.
- [x] Las pruebas pgTAP cubren varios grupos, y las diez pasan con la `0029`.
- [x] Admin: typecheck, pruebas y `check-ui` en verde.
- [ ] QA de Luis en el navegador con grupos reales de varios educadores.
- [ ] `0029` aplicada en la nube (con su autorización).

## Pendientes y siguiente paso

- **Nube:** la `0029` no está aplicada en producción. Hasta aplicarla, la versión nueva de Admin no puede leer los talleres (pide `workshop_educador_grupos`): migración y despliegue de Admin van juntos.
- **Seed:** regenerado pero **no ejecutado**: sobre la base local choca con El Huevo ya registrado; se prueba con el próximo `supabase db reset` que Luis autorice.
- **Hallazgo fuera de alcance:** la tabla de migraciones de `docs/backend.md` no tiene la fila de `0028` (sí está en `supabase/README.md`).

## Log

- 2026-12-01 — Base, Admin y documentación.
  - `0029_varios_grupos_por_taller.sql` ensayada en una transacción que se deshace sobre la base local de Luis (0 talleres con grupo que migrar); las diez pruebas pgTAP corridas igual, con la `0029` dentro de la transacción: **aprobado** (537 comprobaciones; la 10 sube a 42 con los casos de varios grupos y la 04 cambia la columna por la tabla).
  - `supabase migration up --local` (0029 aplicada) y `npm run db:types`.
  - Admin: `npm run typecheck`, `npm test` (127) y `node scripts/check-ui.mjs`: **aprobado**.
  - Navegador (Admin :3000, sesión de Luis), con datos QA creados y borrados desde Admin: «QA Grupo A» y «QA Grupo B» (los dos con Luis, el único educador local) y el taller «QA Dos grupos» en borrador. **Aprobado:** el diálogo marca los dos grupos y cuenta «1 educador elegido»; la sección Educadores muestra los dos; en la base, dos grupos y una asignación; la lista dice «QA Grupo A, QA Grupo B» con «0 de 1 agendadas»; en el detalle, quitar el Grupo A deja el B y la asignación de Luis. Consola sin errores. La base quedó como estaba: 2 talleres, 2 asignaciones, sin grupos.
  - No ejecutado en el navegador: el planificador con la banda de un taller de varios grupos (el taller QA no tenía fecha) y Educators.
  - `./scripts/verify.sh` desde la raíz: **aprobado** (contexto, UI Kit, las cuatro apps con typecheck, pruebas y build; `supabase test db` con la 0029 aplicada: 10 archivos y 537 comprobaciones).
