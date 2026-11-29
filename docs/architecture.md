# Arquitectura

## Topología

```text
                 @playhub/ui  (UI Kit: capa de Nuxt que heredan las cuatro apps; UiRunner y el contrato del runner)
         ┌─────────────────────┼──────────────────────┐
       Admin                 Player                Educators
  admin.nutrinacion.com  player.nutrinacion.com  educator.nutrinacion.com
         │          runner /play/** (público)    web táctil, datos de
         │          + gestión (superadmin)       prueba hasta la 006
         ▼                   │ registra el catálogo
     Supabase  ◀─────────────┘
     (Auth de Admin, Player, Educators y la cuenta del hogar, PostgreSQL, RLS, Storage; el educador entra con correo y PIN, por invitación: decisión 014)

Educators /workshops/<id>/play ── iframe ──▶ runner de Player
          ◀── listo · escena · terminado · salir ──   ── iniciar (guía) ──▶

App del hogar (apps/home, play.nutrinacion.com; lee el catálogo del hogar; la cuenta opcional del adulto es de Supabase Auth y sus perfiles van por `hogar_*`)
  /jugar/<clave>  ── iframe ──▶ runner de Player, en modo casa
  /code/<código>  ── iframe ──▶ /workshop/join de Player y, aprobado, el runner en modo dispositivo
```

Cada app vive en su subdominio y se despliega por separado. Para el navegador, los subdominios de `nutrinacion.com` son el mismo sitio: el iframe de Player dentro de Educators comparte almacenamiento y service worker con Player abierto directamente ([decisión 004](decisions/004-runner-incrustado.md)).

| App | Responsable de | No es responsable de |
|---|---|---|
| Admin | Organizaciones (con sus países, licencia, administradores y colaboradores), educadores y sus grupos, jornadas, workshops (su ciclo) y el planificador; ver el catálogo de storyboards y su guía (Platform) | Construir juegos, registrarlos, publicarlos ni escribir su guía ([decisión 013](decisions/013-contenido-solo-desde-player.md)); registrar personas (participantes) |
| Player | La app de la administración de Nutrinación para construir, probar, registrar y publicar el contenido (estado, países y organización) y escribir su guía (solo superadmin, con Supabase Auth), y el runner público que incrustan las demás apps ([contrato](runner.md)), sin sesión ni Supabase | Ser la app del hogar (`apps/home`) |
| Educators | Experiencia del educador: entrar, ver sus talleres (semana y mes), abrir el taller con el runner incrustado (y darle la guía) y dar el feedback al terminar | Implementar juegos |
| App del hogar | Las familias ([tarea 025](../tasks/025-app-del-hogar.md)): perfiles de los niños en el dispositivo, el catálogo del hogar de su país y su edad con el runner incrustado en modo casa, unirse a un taller con `/code` y la cuenta opcional del adulto (correo y PIN) que guarda los perfiles y lo jugado | Implementar juegos; publicar contenido |

## Cómo se conectan las apps (hoy)

Las apps no comparten estado. El runner se incrusta con el contrato de [runner.md](runner.md); el resto se conecta por URL.

| De → a | Cómo | Qué viaja |
|---|---|---|
| Educators → Player | «Ejecutar» abre `/workshops/<id>/play?mode=live`, que incrusta `<player_url>/play/<clave>?mode=educator&lang=<idioma>` (el storyboard por su clave) (`configuraciones.player_url`) con `UiRunner`; «Ensayar», `?mode=rehearsal`, con el runner en modo `rehearsal` | Por URL, el storyboard y el idioma. Por mensaje (`iniciar`), la guía. Ningún dato personal ni sesión |
| Player → Educators | El runner manda `escena`, `terminado` y `salir`. Con `terminado`, Educators pasa al feedback del taller; con `salir`, vuelve a donde estaba. Solo responde a los orígenes de Admin, Educators y la app del hogar en la base (`configuraciones`) | Índice y carpeta de la escena. Nunca puntos ni respuestas |
| Runner educador ↔ dispositivos | Simulado entre pestañas del mismo navegador (`BroadcastChannel`). El educador manda escena, pausa, reinicios y puntos; del dispositivo solo vuelve su presencia. El código para unirse («PH · 4821») es de prueba | Sin servicio de sesión real todavía |
| App → runner: guía | La app que incrusta el runner se la pasa con `iniciar`. Educators la pide a la base con `educador_guia` (en el modo demo, `app/fixtures/guia-<slug>.json`) | Texto de la guía por escena, saneado al llegar |
| Admin → Player | El detalle del storyboard de la organización incrusta el runner con `UiRunner` en modo `preview` y lo conduce desde su pie. El «Probar» de Platform aún abre otra pestaña con la URL de `configuraciones` (clave `player_url`); pasará a `UiRunner` (tarea 013) | Storyboard y escena |
| Player → Supabase → Admin | «Registrar/Actualizar en la base» (`sincronizar_storyboard`) y «Publicación» (`publicar_storyboard`) en la gestión de Player (decisiones [006](decisions/006-modelo-y-catalogo-desde-player.md) y [007](decisions/007-educador-hogar-y-ciclo-del-workshop.md)); Admin lo lee de la base | La metadata del JSON y las escenas; el estado, los países y la organización |

## Flujo de punta a punta

1. El equipo construye un storyboard y sus escenas en Player.
2. Un superadmin lo registra en la base desde Player: la metadata de su JSON (`clave`, slug, categoría, edición, etiquetas, idiomas…) y sus escenas. Player avisa cuando el build cambia y hay que actualizarlo.
3. En Player se escribe su guía (la cabecera y cada escena, en cada idioma) y se publica en sus países. Admin/Platform solo lo muestra.
4. Una organización programa un taller con un storyboard publicado en alguno de sus países (o personalizado para ella), suelto o dentro de una jornada.
5. Educators muestra el taller en Mis talleres del educador; desde su ventana, «Iniciar taller» abre el runner incrustado en modo educador (Educators le da la guía) y «Ver guía» su preparación.
6. Al terminar el taller en el runner, Educators lleva al educador al feedback del taller (calificación, asistentes, participación, claridad y comentarios; solo del grupo). Al finalizarlo, el taller queda completado.

Los seis pasos funcionan con Supabase local.

## Pendiente

- **App del hogar**: en marcha ([tarea 025](../tasks/025-app-del-hogar.md)); solo Nutrinación publica para ella.

- **Sesión del educador**: en marcha ([decisión 014](decisions/014-educadores-con-cuenta-y-por-invitacion.md), 0019): una cuenta de Supabase Auth por persona (correo y PIN de 6 dígitos), a la que cada organización invita; las funciones `educador_*` saben quién es por la sesión; ve sus workshops de todas las organizaciones que aceptó.
- **Guía en la base**: Educators la lee con `educador_guia` (ya con las claves del runner, más el orden y el título de cada escena que muestra su ficha) y se la pasa al runner con `iniciar` ([decisión 004](decisions/004-runner-incrustado.md)); Player no necesita leer nada. Los modos dispositivo y casa nunca la reciben.
- **Sesión del taller con dispositivos**: un servicio real que sustituya al `BroadcastChannel` (unirse con código, escena, pausa y presencia).

## Límites de datos

- `organizacion`: la unidad de operación ([decisión 011](decisions/011-organizacion-como-unidad-de-operacion.md)): países donde opera, licencia, administradores, colaboradores, educadores, jornadas y talleres.
- Build de Player: la verdad del juego, en sus JSON (`clave`, slug, título, taxonomía y etiquetas, idiomas, escenas, narración, consignas, contenido ejecutable, efectos, Rive y SVG).
- Bucket de Supabase (previsto, tarea 013): las voces de narración, que es lo que pesa.
- Supabase: la copia de la metadata del JSON para filtrar y buscar y la publicación (las registra Player), la guía, la operación y las relaciones. Nada del contenido del juego ni de personas (participantes).
- La `clave` UUID une build y catálogo.
