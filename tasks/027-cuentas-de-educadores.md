---
id: 027
estado: haciendo
prioridad: alta
creada: 2026-11-28
---
# Cuentas de educadores (por invitación) y del hogar en Supabase Auth

## Objetivo

Que un educador tenga una sola cuenta (correo y PIN de 6 dígitos) y entre a cada organización por invitación, como decidió Luis el 2026-11-28 ([decisión 014](../docs/decisions/014-educadores-con-cuenta-y-por-invitacion.md)). Cierra el hallazgo S1 de la [tarea 026](026-hallazgos-de-la-revision-general.md): quien operaba una organización podía llegar a los talleres de un educador de otra probando PIN.

## Alcance

Incluye la base (`0019`), las Edge Functions (`crear-cuenta-educador`, `enviar-codigo-pin` y el ajuste de `enviar-acceso-educador`), Educators (entrar, aceptar la invitación, «Olvidé Mi PIN», cambiar el PIN) y Admin (la invitación del educador en su lista, su alta y su edición).

**La cuenta del hogar** ([decisión 015](../docs/decisions/015-cuenta-del-hogar-en-supabase-auth.md)), añadida el 2026-11-28 a petición de Luis: «Revisa bien la parte… de que la cuenta del padre… quedó con sus tablas propias… Si ese flujo está hecho de que puedo crear perfiles sin problema y las tablas que están en Supabase solo son para sesiones del padre o la cuenta del hogar, entonces pásalo todo a como debería funcionar según el flujo que yo te describo». Revisado: sin cuenta, los perfiles viven en el dispositivo; al crear la cuenta suben solos (`porGuardar` no pregunta si la cuenta no tiene ninguno); de las tres tablas, dos eran la cuenta y sus sesiones (`hogar_cuentas`, `hogar_sesiones`) y la tercera, los perfiles guardados (`hogar_perfiles`), que se queda. Incluye la base (`0020`), `enviar-codigo-hogar`, `crear-cuenta-educador` (termina la cuenta que el hogar dejó a medio crear) y la app del hogar.

Fuera, por ahora:

- (La cuenta del hogar estaba fuera; entró el mismo día, abajo.)
- **Los grupos de educadores** y qué significa «realizado» (tarea 026, A1 y A2): Luis lo discute después.
- **Las invitaciones de Admin** que aparecen solas dentro de la cuenta (tarea 026, S17).

## Criterios de aceptación

- [x] Un educador sin cuenta abre su invitación, elige su PIN y entra. Comprobado en el navegador con un educador de prueba (borrado después).
- [x] Con cuenta, otra organización lo invita y, ya dentro con ese correo, acepta: su perfil muestra las dos organizaciones. Comprobado en el navegador.
- [x] Quien opera una organización no llega a los talleres de un educador de otra: ni con el enlace y su propia cuenta, ni sin sesión, ni dando de alta su correo. pgTAP (`02_acceso_educadores.test.sql`).
- [x] «Olvidé Mi PIN» con el código y «Cambiar PIN» desde el perfil. Comprobado en el navegador con un código generado a mano (sin enviar correo).
- [x] Sin bloqueo por intentos: un PIN equivocado solo dice que no es correcto. Comprobado en el navegador.
- [x] Admin: la lista dice «Pendiente», «Sin invitación» o «Aceptada», y solo ofrece la invitación a quien no la ha aceptado. Comprobado en el navegador (sin enviar ninguna).
- [ ] La invitación llega por correo y el código de «Olvidé Mi PIN» también. Sin probar: no se envió ningún correo sin permiso de Luis.
- [ ] Con cuenta y sin sesión, la invitación pide entrar y acepta (el modo «Ya tienes cuenta. Entra para aceptar»), y «Usar Contraseña» con una cuenta de Admin. Sin probar en el navegador (lo primero lo cubre pgTAP por el lado de la base).
- [x] Hogar: con un perfil en el dispositivo y sin cuenta, crear la cuenta con el código y el PIN: el perfil sube solo, sin preguntar. Cerrar sesión deja el perfil en el dispositivo; un PIN equivocado solo avisa; entrar otra vez; y «Eliminar» borra la cuenta y sus perfiles de la base y deja el dispositivo igual que antes. Comprobado en el navegador con una cuenta de prueba (el envío del código, simulado: no salió ningún correo).
- [ ] Hogar: que el código llegue por correo, «Olvidé Mi PIN» y entrar en un segundo dispositivo con otros perfiles (la pregunta de guardar o quitar). Sin probar en el navegador.
- [ ] Build de las cuatro apps. No ejecutado: los servidores de desarrollo estaban abiertos.
- [ ] Un taller de punta a punta con la cuenta nueva (ejecutar, terminar y reportar) en el navegador. La base lo cubre con pgTAP.

## Pendientes y siguiente paso

- En local, el educador que ya existía quedó como «Sin invitación»: hay que enviársela desde Admin (su PIN anterior ya no existe).
- En la nube ([tarea 012](012-puesta-en-marcha-en-la-nube.md)): desplegar las dos funciones nuevas y dejar la contraseña mínima en 6 sin requisitos (`supabase/README.md`).
- Un educador que también entra a Admin tiene una sola credencial; quien nace como educador y pasa después a administrador entraría a Admin con su PIN. No se hizo nada especial: Admin ya acepta contraseñas de 6 caracteres. Si se quiere Admin más exigente, es pedirle más a la contraseña al crearla o cambiarla en Admin.

## Log

- 2026-11-28 11:27 — Luis: «trabaja la cuenta de los educadores y revisa esta parte de la aplicación del hogar… lo de los grupos lo discutimos luego». Hecho: `supabase/migrations/0019_cuentas_de_educadores.sql` (aplicada en local con `supabase migration up`, sin reset; Supabase reiniciado para servir las funciones nuevas, con los datos intactos), `supabase/functions/crear-cuenta-educador` y `enviar-codigo-pin` (nuevas) y `enviar-acceso-educador`; Educators (`utils/supabase.ts`, `utils/sesion.ts`, `composables/useSesion.ts` y `useTalleres.ts`, `middleware/sesion.global.ts`, `plugins/sesion.client.ts`, `pages/entrar.vue`, `pages/acceso/[token].vue`, `pages/pin.vue`, `pages/cuenta.vue`, `components/CambiarPin.vue` y los textos); Admin (`composables/useEducators.ts`, `components/EducadorAcceso.vue`, la lista, el alta y la edición de educadores y los textos); `supabase/database.types.ts`, `scripts/generar-seed.py` y `supabase/seed.sql`; pgTAP 01, 02 y 07; la decisión 014 y la documentación (`docs/backend.md`, `docs/architecture.md`, `docs/glossary.md`, `supabase/README.md`, los `AGENTS.md` de Educators y Admin, `.harness/project.md`). Comprobado antes de escribir, contra Supabase local: Auth acepta un PIN de 6 dígitos como contraseña, `generateLink` de tipo `recovery` da un código de 6 dígitos y anota `recovery_sent_at`, y el mismo PIN otra vez responde `same_password`. Verificación: `supabase test db`, aprobado (487 pruebas; la 02 pasó de 77 a 90); `npm run typecheck` y `npm test` en Admin (123), Educators (57) y, sin cambios de esta tarea, Player (264) y hogar (34), aprobado; `check-context` y `check-ui`, aprobado; build, no ejecutado. El seed se regeneró y se cargó su parte de cuentas y educadores en una transacción deshecha (el seed entero no se puede cargar sobre la base de QA de Luis sin reset). En el navegador (Educators en `localhost:3002`, Admin en `localhost:3000`), con un educador y una organización de prueba que se borraron al terminar: lo marcado arriba. Documentación de Supabase consultada: Auth no bloquea cuentas por contraseñas equivocadas, limita por conexión; el «Password Verification Hook» es de los planes Team y Enterprise.
- 2026-11-28 11:59 — La cuenta del hogar a Supabase Auth (el pedido de Luis, arriba en «Alcance»). Hecho: `supabase/migrations/0020_cuenta_del_hogar_en_auth.sql` (aplicada en local sin reset; no había ninguna cuenta del hogar que conservar; Supabase reiniciado otra vez), `supabase/functions/enviar-codigo-hogar` y `crear-cuenta-educador`; la app del hogar (`utils/supabase.ts`, `composables/useCuenta.ts`, `plugins/cuenta.client.ts` y un texto); pgTAP 09 reescrita y 02 ajustada (las cuentas de prueba, con el correo confirmado); `supabase/database.types.ts`; la decisión 015 y la documentación (`docs/backend.md`, `docs/architecture.md`, `supabase/README.md`, `apps/home/AGENTS.md`, `.harness/project.md`). Comprobado antes, contra Supabase local: una cuenta creada sin PIN ni confirmar recibe un código de tipo `recovery`, verificarlo la confirma y abre la sesión, el código no vale dos veces, y Auth le guarda una contraseña al azar (por eso «tener PIN» es haber confirmado el correo). Verificación: `supabase test db`, aprobado (496 pruebas; la 09 pasó de 43 a 52); `npm run typecheck` y `npm test` en las cuatro apps, aprobado; `check-context` y `check-ui`, aprobado; build, no ejecutado. En el navegador (`localhost:3003`), lo marcado arriba; los datos del dispositivo quedaron iguales que antes de la prueba y la cuenta de prueba, borrada.
- 2026-11-28 13:15 — Luis: «Confirma los cambios del árbol de trabajo». Commits en `master`, sin push: `1e52bee` (base, funciones, pruebas y seed), `52cd936` (Educators), `f1ec772` (Admin) y `23ad894` (hogar); la documentación y las tareas, en el commit de documentos que sigue.
