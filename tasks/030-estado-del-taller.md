---
id: 030
estado: revision
prioridad: alta
creada: 2026-12-01
---
# El estado del taller: elegirlo en la tarjeta y volver de publicado

## Objetivo

Luis, 2026-12-01: «al crear un taller solo se puede programar, luego al ver el detalle solo se puede cancelar», cuando un taller que aún no se ha dado debería poder cancelarse, ponerse como borrador o en revisión. Y los tres botones del pie («Guardar como Borrador», «Enviar a Revisión», «Publicar») solo dejaban ver el verde.

Causa: desde la base de 2026-10-28 (0004), publicado solo pasaba a finalizado o cancelado, y Admin ofrecía solo lo que la base permitía. Además, el aviso al crear decía siempre «El taller ha quedado programado», también para un borrador.

## Alcance

Acordado con Luis el 2026-12-01 (recomendación aceptada, «Sí, en Publicado»):

- **Base (`0030`):** publicado y sin empezar vuelve a borrador o a revisión; empezado, no. Sus educadores dejan de verlo hasta que se publique otra vez; sus asignaciones se quedan.
- **«Nuevo Taller»:** sección «6 · Estado» (`TallerEstado`) con Borrador, En revisión y Publicado, como la modalidad; empieza en Publicado. Un solo botón, «Guardar»: con Publicado lo pide todo; con los otros, solo el storyboard. El aviso de éxito dice cómo quedó.
- **Detalle:** la misma sección, guardada con «Guardar Cambios»; aviso cuando un publicado pasa a borrador o revisión. Fuera de la cabecera «Publicar» y «Enviar a Revisión», y del menú «Devolver a Borrador». «Cancelar Taller» y «Reprogramar» se quedan aparte (piden motivo o fecha).
- Queda fuera: cancelar un borrador o uno en revisión (para eso, Archivar o Eliminar) y anotar en el historial la vuelta a borrador.

## Criterios de aceptación

- [x] Al crear, el estado se elige en la tarjeta y un solo «Guardar» lo guarda.
- [x] Un publicado sin empezar vuelve a borrador o a revisión desde el detalle; empezado, la base lo rechaza.
- [x] Pruebas pgTAP al día y `./scripts/verify.sh` en verde.
- [ ] QA de Luis.
- [ ] `0030` aplicada en la nube (con la `0029`, y con su autorización).

## Pendientes y siguiente paso

- **Nube:** `0029` y `0030` sin aplicar; van antes del despliegue de Admin (tarea 029).

## Log

- 2026-12-01 — Base y Admin.
  - `0030_publicado_vuelve_a_preparacion.sql` (redefine `workshops_valida_estado`). Las diez pruebas pgTAP, con la `0030` en una transacción que se deshace: **aprobado** (la 04 cambia «publicado no vuelve a borrador» por ida y vuelta a borrador y a revisión; la 10 suma que uno empezado no vuelve). Después, `supabase migration up --local`.
  - Admin: `TallerEstado`, «Nuevo Taller» con un solo «Guardar», el detalle con la sección y `guardarCambios` con el estado. `npm run typecheck`, `npm test` (127) y `check-ui`: **aprobado**.
  - Navegador (Admin :3000, sesión de Luis), con el taller QA «QA Estado» creado y borrado desde Admin. **Aprobado:** la sección Estado con Publicado marcado y un solo «Guardar»; con el formulario vacío marca en coral lo que falta; lleno, «Quedó publicado: sus educadores ya lo ven.»; en el detalle, la cabecera con «Cancelar Taller» y ⋮; elegir Borrador muestra «Sus educadores dejan de verlo hasta que lo publiques.» y activa «Guardar Cambios»; guardado: etiqueta Borrador y «Vuelve a borrador.»; de nuevo Publicado: PUBLICADO en la base. Consola sin errores. La base quedó como estaba (2 talleres, 2 asignaciones).
  - No ejecutado en el navegador: guardar como En revisión desde «Nuevo Taller» (lo cubren la prueba 04 y el mismo camino).
  - `./scripts/verify.sh` desde la raíz: **aprobado** (las cuatro apps; `supabase test db` con 0029 y 0030: 10 archivos y 541 comprobaciones).
