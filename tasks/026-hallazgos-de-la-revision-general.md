---
id: 026
estado: finalizada
prioridad: alta
creada: 2026-11-28
---
# Hallazgos de la revisión general de las apps, la base y el runner

## Objetivo

Conservar, con su evidencia, lo que encontró la revisión del 2026-11-28 (Luis: «analiza las aplicaciones actuales, busca errores de código o cosas mal implementadas… encuentra cómo se conectan dichas apps, también corrobora que todo el código del runner en el player sea un motor que se puede reutilizar… con todos los storyboards»). Es una lista de hallazgos, no un plan: qué se corrige, en qué orden y qué se descarta lo decide Luis.

## Alcance

Incluye los hallazgos de Admin, Educators, la app del hogar, la gestión de Player, el kit, el servidor de Player, la base y el runner. La revisión no cambió código; lo que se corrige después se marca en su hallazgo (**Corregido**, con la fecha) y se anota en el log.

Cómo leer cada hallazgo:

- **Gravedad:** alta, media o baja.
- **[C]** comprobado en la revisión principal contra el código, o medido.
- **[L]** leído en los dos lados por una revisión delegada, sin reproducir.
- **[P]** plausible: se dice qué faltó para cerrarlo.

Ya conocido y no repetido aquí: lo de las tareas [012](012-puesta-en-marcha-en-la-nube.md), [013](013-runner-en-el-aula.md), [015](015-pendientes-de-admin-y-educators.md) y [025](025-app-del-hogar.md).

## Hallazgos

### S · Seguridad y base

- **S1 · alta · [C] · Corregido el 2026-11-28** ([tarea 027](027-cuentas-de-educadores.md), [decisión 014](../docs/decisions/014-educadores-con-cuenta-y-por-invitacion.md): el educador tiene una cuenta de Supabase Auth y entra a cada organización solo aceptando su invitación con esa cuenta). El PIN de un educador de otra organización se adivinaba sin que saltara el bloqueo. `educador_entrar` junta todos los accesos del mismo correo cuyo PIN coincide y la respuesta lista sus organizaciones; con un acceso que coincide nunca se cuenta un fallo. Quien opera una organización da de alta el correo de la víctima, le pone un PIN que conoce y prueba PIN (`educador_cambiar_pin` + `educador_entrar`, o `educador_crear_acceso` + `educador_usar_acceso`) hasta que la sesión trae dos organizaciones. `supabase/migrations/0013_enlace_de_acceso_educadores.sql:51-64`, `:148-154`, `:235-255`; lo muestra `supabase/tests/database/02_acceso_educadores.test.sql:257-270`. No explotado.
- **S2 · media · [C la política, L el alcance]** Un administrador añade como colaborador a cualquier perfil y, con eso, lee su ficha (correo, teléfonos, `superadmin`). `organizacion_colaboradores_gestion` solo comprueba que la organización sea suya. `supabase/migrations/0005_rls.sql:203-205`, `:97-104`.
- **S3 · media · [L] · Corregido el 2026-11-28** (tarea 027: sin bloqueo, en Educators y en el hogar). El bloqueo por correo deja fuera a cualquiera indefinidamente (5 fallos y uno cada 15 minutos) y delata qué correos existen (`bloqueado` frente a `credenciales`). En el hogar no hay salida: `hogar_confirmar` también devuelve `bloqueado`. `0006_acceso_educadores.sql:169-178`, `0018_cuenta_del_hogar.sql:118-127`, `:191-193`.
- **S4 · media · [L]** `enviar-codigo-hogar` manda correo a cualquier dirección con la anon key; el freno es solo por dirección. Gasta la cuota y la reputación del remitente que comparten las invitaciones. `supabase/functions/enviar-codigo-hogar/index.ts:87-104`.
- **S5 · media · [L]** Quien opera (también un colaborador) puede, por la API, borrar la asignación de un taller ya dado y con ella su cierre, o dejar un publicado sin educador. `0005_rls.sql:269-274`, `0004_operacion.sql:840-857`.
- **S6 · media · [L]** Borrar una jornada falla si alguno de sus talleres usa un storyboard archivado o sin el país: el `set null` vuelve a pasar por `workshops_valida`. `0004_operacion.sql:182`, `:353-372`. Sin prueba.
- **S7 · baja · [C]** El canal del taller es público: quien tenga el código puede mandar `cierre`, `estado` u `orden` como si fuera el educador, y los dispositivos lo obedecen sin preguntar a la base. `apps/player/app/runner/RunnerFrame.vue:1406-1412`, `apps/player/app/pages/workshop/join/[codigo].vue` (`esperar`), `apps/player/app/runner/conexion/realtime.ts:40-64`. El código (31^6) no tiene límite de intentos.
- **S8 · baja · [C]** `workshop_empezado` y `finalizar_workshops_vencidos` son `security definer` y ninguna migración les quita el permiso de `anon`. `0004_operacion.sql:588`, `:776`.
- **S9 · baja · [L] · Corregido el 2026-11-28** (tarea 027: lo hace Supabase Auth, en Educators y en el hogar). Cambiar el PIN desde la cuenta no cerraba las demás sesiones del educador (30 días). La sesión del hogar dura un año y `hogar_eliminar_cuenta` solo pide el token. `0013_…:252`, `0018_…:111`, `:248-253`.
- **S10 · baja · [L]** `canjear-invitacion` no es atómica ni de un solo uso; reinvitar a un colaborador desactivado no lo reactiva y la invitación queda usada; el cambio de titular son dos `update` sueltos. `supabase/functions/canjear-invitacion/index.ts:92-109`, `:171-223`.
- **S11 · baja · [L]** El correo de acceso lleva texto libre del operador (nombre y correo del educador) desde el remitente oficial; si `admin_url` o `educators_url` están vacías, el enlace sale del `Origin`. `supabase/functions/enviar-acceso-educador/index.ts:151-162`.
- **S12 · baja · [L]** La cuenta del hogar guarda sin tope real: `terminados` limita elementos pero no tamaño, `avance` no tiene tope y los perfiles eliminados no se purgan. `0018_…:64-65`, `:292-298`.
- **S13 · baja · [L]** El titular actual puede borrar o rebajar la invitación de titular que emitió el superadmin. `0005_rls.sql:217-227`.
- **S14 · baja · [P]** Un taller con cierre pero sin `iniciado_en` se puede reprogramar. Faltó ver si las apps llegan ahí sin la API. `0004_operacion.sql:588-593`, `:653-656`.
- **S15 · por decidir · [P]** La licencia `SUSPENDIDA` o `VENCIDA` no restringe nada. `perfiles.email` no sigue un cambio de correo en Auth.
- **S17 · media · [C]** Una invitación de Admin no prueba que el correo sea de quien la abre, y una cuenta acepta cualquier invitación a su correo. Quien opera la organización A invita a un correo ajeno, copia el enlace ([decisión 012](../docs/decisions/012-invitaciones-por-correo.md)) y crea él la cuenta con una contraseña suya (`createUser` con `email_confirm: true`); si después la organización B invita a ese correo, la invitación le sale en su bandeja (se listan por correo) y la acepta: queda de administrador o colaborador de B. `supabase/functions/canjear-invitacion/index.ts:192-196`, `:237-240`, `apps/admin/app/composables/useInvitaciones.ts:115-126`. No explotado. Hay que cerrarlo antes de copiar este flujo para los educadores.
- **S18 · alta · [C] · Corregido el 2026-11-28** (0021, [decisión 016](../docs/decisions/016-una-clave-y-olvide-mi-clave.md): el enlace desaparece; recuperar es «Olvidé mi contraseña» con un código al correo). Con una sola cuenta para Admin, Educators y el hogar, el enlace de recuperación que genera el titular (0010) daba la cuenta entera: con él se entraba a Educators como esa persona en otra organización y a la app del hogar con los perfiles de sus hijos. `recuperacion_autorizar` solo miraba el acceso a otras organizaciones en Admin.
- **S19 · media · [C] · Corregido el 2026-11-28.** Cerrar sesión en Admin era global (`signOut()` sin `scope`): cerraba también Educators y la app del hogar de esa persona en todos sus dispositivos. `apps/admin/app/composables/useAuth.ts`.
- **S20 · baja · [C] · Corregido el 2026-11-28.** `canjear-invitacion` daba por «ya tiene cuenta» a quien dejó a medias la del hogar (hay perfil, pero no clave): la invitación de Admin le pedía iniciar sesión sin tener con qué. Ahora pregunta con `usuario_de_correo` y termina esa cuenta, como `crear-cuenta-educador`.
- **S21 · [C] · Corregido el 2026-11-28** (decisión 016: un selector «PIN / Contraseña» en las tres apps públicas, `UiSecretInput`). La clave se llamaba «contraseña» en Admin y «PIN» en Educators y en el hogar, y es la misma. Quien tiene contraseña con letras no entra a la app del hogar (su campo solo acepta 6 dígitos; Educators tiene «Usar Contraseña»), y si usa «Olvidé Mi PIN» ahí, su contraseña de Admin pasa a ser ese PIN. Luis, 2026-11-28: «cómo se trata la diferencia… en qué aplicación se usa contraseña y en cuáles se recomienda usar un PIN… es confuso». `apps/home/app/composables/useCuenta.ts` (`entrar`).
- **S16 · cobertura** Sin prueba pgTAP: los permisos de S8, el caso negativo de S1 y S2, `update` sobre `invitaciones`, S5, S6, `educador_salir`, los límites del hogar y el tope de 1.000 dispositivos.

### A · Admin

- **A1 · alta · [C]** El planificador deja arrastrar a otro día un taller ya realizado: la tarjeta es arrastrable en cualquier estado, `updateFecha` manda `update({ fecha })` y la base no valida si el estado no cambia. `apps/admin/app/composables/useWorkshops.ts:361-370`, `usePlanner.ts:185-188`, `components/PlannerWorkshopCard.vue:6`, `supabase/migrations/0004_operacion.sql:622-630`.
- **A2 · alta · [C]** «Realizado» no significa lo mismo en las listas (todas las asignaciones completadas) que en el reporte (al menos un cierre). Con un grupo de tres educadores y uno que cierra, el reporte lo cuenta y Talleres lo deja en «Falta el reporte». `useWorkshops.ts:166-179`, `0005_rls.sql:350-374`.
- **A3 · media · [L]** Un error de lectura deja la lista vacía sin aviso. `useWorkshops.ts:248-267` y el mismo patrón en `useEducators.ts:129`, `useJornadas.ts:87`, `useLugares.ts:72`, `useAudiencias.ts:91`, `useProgramas.ts:85`, `useStoryboards.ts:131`, `useColaboradores.ts:58` y `usePaises.ts:27`. Consecuencia plausible: guardar un taller con la lista de jornadas fallida manda `jornada_id: null` (`useWorkshopWizard.ts:389`).
- **A4 · media · [L]** Cambiar de organización estando en `/organizacion` deja talleres y equipo de la anterior hasta navegar. `components/LayoutSwitcher.vue:113-117`, `composables/useAlDia.ts:9-13`.
- **A5 · media · [L]** «Storyboards» lista los que la organización activa no puede usar (superadmin, o quien opera dos organizaciones en países distintos); la base los rechaza al guardar. `useStoryboards.ts:131-136`, `0005_rls.sql:235-241`.
- **A6 · media · [L]** La bandeja de invitaciones compara el correo distinguiendo mayúsculas; una invitación a `Ana@Org.com` no le aparece a quien ya tiene cuenta. `useInvitaciones.ts:123`, `:162-166`. Además embebe `organizaciones ( id, nombre )` que la RLS no deja ver al invitado: el título sale «…en —» (`:24-27`).
- **A7 · media, latente · [L]** Listas sin paginar: PostgREST corta en 1.000 filas y, con orden ascendente, se pierden los próximos. `useWorkshops.ts:248-264`, `useEducators.ts:145`, `supabase/config.toml:19`.
- **A8 · media · [L]** El formulario del grupo de educadores pierde lo escrito cada vez que la lista se relee. `pages/organizacion/educators/grupos/[id].vue:185-190`.
- **A9 · media · [L]** Crear un taller no es atómico: si falla la asignación o el publicar, el formulario sigue en modo nuevo y cada intento crea otro borrador. `useWorkshops.ts:334-352`, `pages/organizacion/workshops/new.vue:175-180`.
- **A10 · baja · [L]** Nadie escucha `onAuthStateChange`; cerrar sesión no limpia las listas en memoria. `composables/useAuth.ts:89-94`, `middleware/auth.global.ts:7-9`.
- **A11 · baja · [L]** Las listas de Platform no descartan respuestas viejas al escribir en el buscador. `pages/platform/storyboards/index.vue:122-142` y tres más.
- **A12 · baja · [L]** Designar titular son dos `update` sin transacción y la página ignora el error. `composables/usePlatform.ts:365-377`.
- **A13 · baja · [L]** Nadie escribe el estado `EXPIRADA`: el filtro sale siempre vacío y las vencidas siguen como «Pendiente». `pages/platform/invitaciones/index.vue:154`.
- **A14 · baja · [L]** El alta de educador busca el correo con `ilike` sin escapar `_` ni `%`. `useEducators.ts:242-248`.
- **A15 · baja · [L]** Código muerto (`toggleEducator`, `toggleGroup`, `formatDateLong`, `hasPreselectedStoryboard` en `useWorkshopWizard.ts`), «Ayuda» sin acción (`LayoutHeader.vue:226`), `eliminar` que convierte cualquier error en «Tiene talleres» (`useLugares.ts:200-205` y dos más) y `duplicarTaller` que guarda el título ya resuelto (`useWorkshops.ts:562`).

### E · Educators

- **E1 · alta · [C]** Si `educador_iniciar` falla una vez, no se reintenta ni se avisa: `empezado = true` se pone antes de conocer el resultado. El taller real corre sin QR, sin `iniciado_en` y con los seis dispositivos de prueba del runner. `apps/educators/app/components/RunnerDelTaller.vue:84-90`, `composables/useTalleres.ts:137-143`, `apps/player/app/runner/RunnerFrame.vue:1168`.
- **E2 · media · [C la carrera, L el efecto]** Al terminar, una carrera de 4 s abre el reporte con la lista vieja y se envía `dispositivos: null`; si `educador_terminar` falla no hay reintento. `RunnerDelTaller.vue:94-101`, `pages/workshops/[id]/report.vue:101-128`.
- **E3 · media-baja · [L]** Cada «Ejecutar» cambia la llave de la conexión: con dos educadores en el mismo taller, o dos pantallas, la primera se queda sin poder aprobar y el primero que termina cierra la del otro. `0006_acceso_educadores.sql:459-461`, `:499`.
- **E4 · baja · [P] · Corregido el 2026-11-28** (tarea 027: la sesión es de Supabase Auth y se renueva sola). La sesión duraba 30 días fijos; si caduca a mitad del taller, saca al educador y desmonta el runner. `useTalleres.ts:53`, `:66-68`, `useSesion.ts:124-127`.
- **E5 · baja · [L]** `disponible` no «se decide al abrir»: es un `computed` y el runner se desmonta un instante antes del reporte. `RunnerDelTaller.vue:74-75`.
- **E6 · baja · [L]** En modo demo el runner no abre: sin Supabase no hay dirección de Player. `composables/useUrlsDeLasApps.ts:9-10`. `apps/educators/AGENTS.md` aún habla de una variable de Player que ya no existe.

### H · App del hogar

- **H1 · media · [C] · Corregido el 2026-11-28** (se vuelve a preguntar a 1 s, 2 s, 5 s y cada 10 s, al recuperar la conexión y al volver a la app; `utils/direccion-de-player.ts`, con prueba). Si la lectura de `configuraciones` fallaba una vez, la dirección de Player quedaba en `null` toda la sesión: no se puede jugar ni unirse hasta reiniciar, sin error ni salida. `apps/home/app/composables/useUrlDePlayer.ts:7-12`.
- **H2 · media · [C]** Un perfil eliminado sin sesión se borra de la cuenta al volver a entrar, sin preguntar. `composables/useHogar.ts:79-80`, `utils/cuenta.ts:56-60`, `:82-90`.
- **H3 · media · [L]** Al sincronizar gana el perfil entero más nuevo: `terminados` y `avance` se sustituyen, no se unen. Un PIN nuevo cierra las demás sesiones sin aviso, y lo jugado en el otro dispositivo se pierde al volver a entrar. `utils/cuenta.ts:82-104`, `0018_…:304-308`.
- **H4 · media-baja · [L]** La pregunta «guardar o quitar» vive solo en memoria: recargar con el diálogo abierto sube los perfiles sin preguntar. `composables/useCuenta.ts:43`, `:131-137`.
- **H5 · media-baja · [C]** `/code/<código>` incrusta Player con un iframe a secas: sin espera de `listo`, sin error ni salida. El listener comprueba el origen pero no `event.source` (lo pide `docs/runner.md` §5), y el nombre del niño viaja en la URL (`?nombre=`), cuando el contrato dice que la URL no lleva datos personales. `pages/code/[codigo].vue:21`, `:50-58`, `:64-74`.
- **H6 · baja · [L]** Una subida que falla bloquea también la bajada, en silencio (más de 20 perfiles). `useCuenta.ts:108-115`.
- **H7 · baja · [P]** Un reloj mal puesto decide quién gana la sincronización. `utils/cuenta.ts:84`.
- **H8 · baja · [P]** Dos ventanas se pisan en `localStorage`. `useHogar.ts:42-48`.
- **H10 · [C] · Corregido el 2026-11-28** ([tarea 027](027-cuentas-de-educadores.md), [decisión 015](../docs/decisions/015-cuenta-del-hogar-en-supabase-auth.md)). La cuenta del adulto no pasaba por Supabase Auth y bloqueaba 15 minutos tras 5 PIN equivocados. Luis, 2026-11-28: «la cuenta del hogar sí pasa por Supabase, al menos es lo que yo pedí» y «yo no pedí esto» (el bloqueo). El flujo sí es el que describe: correo, código que llega al correo y PIN. Sin el bloqueo y sin Supabase Auth, nada frena los intentos contra `hogar_entrar`. Pendiente de llevarla al modelo de la tarea 027. `supabase/migrations/0018_cuenta_del_hogar.sql`, `apps/home/app/composables/useCuenta.ts`.
- **H9 · baja · [L]** Errores del catálogo que pasan por «vacío» en Explorar y en una unidad. `composables/useCatalogo.ts:11-12`, `:35`. `usePaises.ts:10` no filtra `activo`.

### P · Gestión de Player

- **P1 · visible hoy · [C]** «Storyboards en el hogar» pinta `row.eje`, que no existe: la columna Categoría sale vacía y bajo el título se lee `/el-huevo`. `apps/player/app/pages/hogar/index.vue:61`, `:64`, `:110-118`.
- **P2 · media · [C el mecanismo]** Con la sesión perdida (por ejemplo, tras cerrar sesión en Admin, que es global), la guía dice «guardada» sin guardarse: los `update` no miran si tocaron filas y nadie escucha `onAuthStateChange`. `composables/useCatalogoBase.ts:243-264`, `composables/useSesion.ts:15-39`.
- **P3 · media · [C] · Corregido el 2026-11-28** (sin fallo → sin cierre; a quien no es superadmin y al salir, solo la sesión de Player en ese navegador; una sola comprobación a la vez). `useSesion` cerraba la sesión global (también la de Admin) si falla la lectura del perfil o si entra quien no es superadmin: ignora el error y llama `signOut()` sin `scope`. `useSesion.ts:25-33`. `cargada = true` se pone antes de los `await` (`:17`).
- **P4 · media · [L]** Dos personas en la misma escena se borran la guía entre idiomas: el guardado reemplaza las 12 secciones con todos los idiomas. `pages/storyboards/[clave]/guia/[escena].vue:112-131`, `useCatalogoBase.ts:250-252`.
- **P5 · media · [L]** Anterior, siguiente, «Probar esta escena» y «Cancelar» descartan lo escrito sin avisar. `guia/[escena].vue:8-53`.
- **P6 · media, latente · [L]** El catálogo busca por `slug` y no por clave: con el mismo slug en dos ejes, el segundo muestra y cambia el estado del primero. `useCatalogoBase.ts:161-164`, `composables/useStoryboards.ts:41-43`.
- **P7 · baja · [L]** Publicar son dos llamadas (`publicar_storyboard` y `publicar_storyboard_hogar`); un país desactivado ya asignado bloquea cualquier guardado. `useCatalogoBase.ts:272-291`, `0003_contenido.sql:241-245`.
- **P8 · baja · [L]** La cabecera describe mal las páginas desde que la URL va por clave. `components/LayoutHeader.vue:43-44`.
- **P9 · baja · [L]** Menores: `validarMetadata` no valida que `key` sea UUID ni la duración entera (`utils/storyboardMetadata.ts:196-206`); reordenar unidades son N `update` (`composables/useUnidadesEstudio.ts:84-95`); `siguientePaso` sin uso (`utils/catalogoResumen.ts:167`).

### V · Servidor de Player

- **V1 · media · [C]** Cada carga de `/play/**` y `/workshop/**` espera a la base sin límite de tiempo cuando caduca el minuto de memoria: el `fetch` no lleva `AbortSignal`. Si Player arrancó con la base caída, sale solo `'self'` y nadie puede incrustarlo. `apps/player/server/middleware/marco-del-runner.ts:13-24`, `packages/ui/app/utils/urls-de-las-apps.ts:28`.
- **V2 · baja · [L]** `frame-ancestors` solo cubre `/play/` y `/workshop/`: la entrada y la gestión se pueden incrustar. `marco-del-runner.ts:28`.

### K · UI Kit

- **K1 · media · [L, sin reproducir]** Los avisos quedan debajo del velo de un `UiDialog` (`z-[100]` frente a la capa superior de `showModal()`). `packages/ui/app/components/ui/UiToaster.vue:4`.
- **K2 · media · [P]** `UiDialog` se cierra al soltar el ratón fuera tras arrastrar desde dentro. `UiDialog.vue:82-88`. Falta probar en navegador.
- **K3 · media-baja · [P]** `UiSelect`: Escape cierra también el diálogo que lo contiene, el foco no vuelve al botón y la opción activa no se desplaza a la vista. `UiSelect.vue:167-192`.
- **K4 · baja · [L]** `UiDataTable` vuelve a la página 1 cada vez que cambia `rows`, la fila clicable no tiene teclado y `rows` es `any[]` (por eso el typecheck no vio P1). `UiDataTable.vue:42-47`, `:94`, `:170-172`.
- **K5 · baja · [P]** `copiarTexto` en http pone su `textarea` en `body`, inerte bajo un diálogo modal. `packages/ui/app/utils/portapapeles.ts:11-23`.

### R · Runner

Lo que está bien: el motor (`engine/`, `useDrag`, `useHold`, `useDemo`) no nombra contenido y tiene pruebas; las 11 plantillas tienen su tiempo de juego, ninguna usa temporizadores sueltos, las que arrastran cortan el gesto al bloquearse y todo personaje de Rive lleva `:paused`; el contrato se valida en los dos lados. Solo existe un storyboard (El huevo): la reutilización no está probada con un segundo.

- **R1 · media · [C]** Cuatro plantillas llevan en el código el lienzo del huevo (164 × 192, dibujado de y 16 a 176) para lo que se ve o viaja, en vez de traer la medida de la escena como hacen los apoyos (`SupportSpec`): `templates/TemplateHistoria.vue:199`, `TemplateDestapar.vue:99-100`, `:127`, `TemplateColocar.vue:103-114`, `TemplateEstaciones.vue:164`. Historia y Destapar fijan además el tamaño y los pies del ave (`TemplateHistoria.vue:173`, `TemplateDestapar.vue:86`); Comer y Señalar los leen de `defaults.character`. Estaciones es una cocina (`defaults.stove`, `flame`, `plate`). El lienzo de 164 × 192 no figura en `estructura.md` como convención.
- **R2 · alta en Android · [C, medido en escritorio]** Cada `RiveCharacter` abre su propio contexto WebGL2 (`@rive-app/webgl2` con `useOffscreenRenderer` en su valor por defecto, falso) y las escenas visitadas no se desmontan. En El huevo, al llegar a la Despedida: 9 escenas montadas y 8 contextos; 11 si se destapan las tres aves. Chrome permite 16 en escritorio y 8 en Android; al pasarse, pierde el más antiguo. Sin medir en tableta. `apps/player/app/runner/RiveCharacter.vue:110-118`, `RunnerFrame.vue:190-191`. Forzada la pérdida en escritorio (nueve contextos de relleno al llegar a la Despedida): se pierde el de la gallina de Origen y, al volver a esa escena, sale un recuadro blanco en su lugar y Rive lanza `RuntimeError: memory access out of bounds` desde `fit()` (`RiveCharacter.vue`, `resizeDrawingSurfaceToCanvas`); los demás personajes siguen pintándose.
- **R3 · media · [C]** El contenido no se valida. Fallan en silencio: una escena sin `scene.json` (se salta, `content.ts:79`); una plantilla que no existe o una escena sin plantilla ni `scene.vue` (cae en Anuncio, `RunnerFrame.vue:621-627`); un dibujo o un ítem que no existe (`content.ts:92-93`); una carpeta distinta del `slug` (el storyboard queda sin escenas y el marco falla en `RunnerFrame.vue:598`); dos claves iguales; en Historia, un recorrido que es prefijo de otro nunca se completa (`TemplateHistoria.vue:407`). Ninguna prueba recorre `content/` salvo las voces y las portadas.
- **R4 · media, crece con el catálogo · [C]** Todos los dibujos de la librería van dentro de un solo JavaScript (`apps/player/nuxt.config.ts:49`): 71 dibujos, 413 KB en el build del 2026-11-27 (el mayor, 64 KB). Todos los `storyboard.json`, `datos.json` y `scene.json` de todos los storyboards entran también enteros (`content.ts:11-13`, `eager`). Cada dispositivo descarga lo de todos para jugar uno.
- **R5 · media · [C]** La voz del navegador está fija en español de México aunque el storyboard esté en otro idioma: `speak` no recibe el idioma. `audio/speech.ts:14`, `:27`, `:38`, `audio/narration.ts:98-105`.
- **R6 · baja · [C] · Corregido el 2026-11-28** (un temporizador por dispositivo). La nota de un dispositivo («Liberado», «Reiniciado») se quedaba pegada si antes de 2 s se anotaba otro: había un solo temporizador para todos. `RunnerFrame.vue:1187-1192`.
- **R7 · baja · [C]** El modo casa abre el canal de demostración y manda `cierre` por él al salir. `RunnerFrame.vue:1581`, `:965`.
- **R8 · baja · [C]** El marco sabe cosas de las escenas: que `anuncio` no es un juego (`RunnerFrame.vue:496`, `:931`) y que la primera y la última escena van sin pausa de dispositivos, por su posición (`:897`).
- **R9 · baja · [C]** Un `.riv` que falla al descargarse no se vuelve a pedir: queda guardada la promesa rechazada. `rive.ts:27-37`.
- **R10 · baja · [P]** El reloj no acota el tiempo entre cuadros (`engine/ticker.ts:18-22`) y un dispositivo no se pausa al ocultarse (`RunnerFrame.vue:1656`): tras suspenderse la página, lo que tarda podría completarse de golpe. Sin medir.
- **R11 · sin estrenar** Ninguna escena usa Colocar, Señalar ni la física libre (`engine/physics.ts`); de `useTimers.ts` solo se usa `replay`.

### D · Documentación desfasada

Corregido el 2026-11-28, salvo el punto de la tarea 015 (es de Luis). Estaba así:

- `.harness/project.md`: tres apps y base `0001`–`0016` (son cuatro y llega a `0018`); «sin comunidades, participantes ni hogar».
- `docs/architecture.md`: el diagrama no tiene la app del hogar.
- `docs/runner.md` §5: orígenes permitidos «los de Admin y Educators»; el código incluye el hogar.
- `apps/player/AGENTS.md`: «No es la app del hogar, que no se construye ahora», y después la describe.
- `supabase/README.md:34`: «debe listar 0001 a 0017»; `:14` y `docs/backend.md:170`: las jornadas «se borran al quedarse vacías». `docs/backend.md:127`: «`anon`: no tiene ninguna política» (tiene dos); `:147`: las apps usan `disponible_para_organizacion` (ninguna la llama).
- `package.json` de la raíz: «Admin, Player y Educators».
- [Tarea 015](015-pendientes-de-admin-y-educators.md), punto 1: ya no describe el código; «Reportar» y «Editar» existen.

## Criterios de aceptación

- [ ] Cada hallazgo corregido y verificado, pasado a su propia tarea o descartado por Luis con motivo.

## Pendientes y siguiente paso

**Cerrada el 2026-12-01.** Lo de abajo quedó sin hacer en esta tarea; si todavía hace falta, va en una tarea nueva.

Luis decide el orden.

Dicho por Luis el 2026-11-28, tras aclararle los puntos 3, 4 y 6:

- **Acceso del educador (S1):** «el educador cree una cuenta normal autenticada en Supabase»; quien lo invita «le manda la invitación al igual que a un colaborador/administrador»; con el enlace, «si no tiene cuenta», elige su PIN, y «si ya tiene cuenta solo acepta la invitación y es parte de esa ORG»; el admin «no genera/restablece códigos de acceso sino que manda invitaciones». En la app, con más de una organización, «seleccionar cuál quiere ver o se le muestran los talleres marcados con dicha ORG». Preguntó si es así; la respuesta con el detalle está pendiente de su confirmación. Cambia la [decisión 005](../docs/decisions/005-base-nueva-y-acceso-educador.md).
- **«Realizado» (A2):** dado por un solo educador «es válido para mostrarlo en el reporte», pero «se tiene que hacer saber que hay 2 educadores pendientes de enviar su reporte o realizarlo»; «esto requiere muy buen análisis».
- **Reprogramar (A1):** «si el taller ya se dio, no se debería poder reprogramar a otra fecha»; para los que faltan, «realmente sería copiarlo», disponible solo para ellos, o con nuevo lugar, hora o educador.
- **P1** queda para después: quiere entenderlo antes.

Dicho por Luis el 2026-11-28, en su segunda respuesta:

- **Sin bloqueo de cuentas:** «¿y yo para qué quiero bloquear una cuenta?, ni datos críticos que se manejan aquí… ni en la del hogar debería haber eso». El PIN se queda («mucho más sencillo de recordar que contraseñas») y «solo debe cumplir los requisitos de 6 dígitos».
- **Educadores, por invitación como los administradores:** «el admin crea una invitación para un educador como hoy se crean las invitaciones para los admin, le llega el correo con esa invitación, con el edge function que se valida esa invitación se verifica si la cuenta existe o no y simplemente al aceptar la invitación se procede a establecer el PIN que sirve como contraseña o se pasa a la cuenta existente». Nadie se registra solo como educador: «un educador solo puede existir porque alguien lo invita».
- **Grupos de educadores:** que un taller sea una sola cita «es un error de concepto»; «eso de tener grupos de educadores no tiene mucho sentido, debido a que cada taller tiene su lugar… a menos que sea una jornada»; «esto hay que analizarlo y buscar la solución». Sin decidir.

Orden propuesto el 2026-11-28, sin decidir:

1. **E1 y E2**, el inicio y el fin del taller en Educators: es el único camino por el que un taller real queda anotado.
2. **R2**, antes de la prueba en tabletas ([tarea 013](013-runner-en-el-aula.md)): Rive trae `useOffscreenRenderer` para compartir un contexto; hay que medirlo en la tableta.
3. **S1**, corregido el 2026-11-28 (tarea 027). Quedan S2, S5, S8 y S17 antes de la nube ([tarea 012](012-puesta-en-marcha-en-la-nube.md)). La cuenta del hogar (H10), corregida el mismo día.
4. **A2 y A1**: A2 pide decidir qué significa «realizado» con varios educadores.
5. **R3 y R1**, antes del segundo storyboard: primero la prueba que recorre `content/`.
6. Sueltos y cortos: P1 (pendiente). P3, H1, R6 y la documentación (D), corregidos el 2026-11-28.

Puede esperar: A7 y R4 (hasta que crezcan los datos y el catálogo), H3 (regla de la [tarea 025](025-app-del-hogar.md)) y el kit (K).

## Log

- 2026-11-28 08:29 — Creada tras la revisión (Luis: «Sí, regístralos»). Revisión de solo lectura: la principal leyó el contrato, el marco, el motor, la carga del contenido y parte de las plantillas; cuatro revisiones delegadas leyeron Admin, Educators y hogar, la base, y la gestión de Player con el kit. Verificación desde la raíz: `node scripts/check-context.mjs` y `node scripts/check-ui.mjs`, aprobado; `npm run test` en las cuatro apps, aprobado (123 + 264 + 54 + 27 pruebas); `npm run typecheck` en las cuatro, aprobado; `supabase test db`, aprobado (474 pruebas); build de las apps y laboratorio del kit, no ejecutados (servidores de desarrollo abiertos). R2 se midió en `http://localhost:3001/play/<clave>?mode=preview` pasando las nueve escenas. Sin leer a fondo: Comer, Resumen, Abrir, Repasar, Señalar, Beber y Anuncio (solo sus medidas y reglas comunes), `runner.css` y el service worker en un navegador.
- 2026-11-28 08:36 — Luis: «antes de hacer commits revisa qué es lo más importante de abordar». R2 probado en el navegador forzando la pérdida de un contexto (ver R2): sube a alta en Android. Añadido el orden propuesto en «Pendientes y siguiente paso»; no es una decisión.
- 2026-11-28 10:13 — Luis: «corrige todo el resto que te digo y los otros 4 puntos… para luego abordar el primero» y «analiza todo lo que te menciono y dame detalles de cómo abordarías las soluciones». Corregidos P3, H1, R6 y D; S1, A2 y A1 quedan en análisis hasta que confirme el enfoque (piden migración). Archivos: `apps/player/app/composables/useSesion.ts` y `pages/entrar.vue`; `apps/home/app/utils/direccion-de-player.ts` (nuevo), `composables/useUrlDePlayer.ts` y `tests/direccionDePlayer.test.ts` (nuevo); `apps/player/app/runner/RunnerFrame.vue`; y los documentos de D (`AGENTS.md`, `README.md`, `package.json`, `.harness/project.md`, `docs/architecture.md`, `docs/runner.md`, `docs/backend.md`, `supabase/README.md`, `apps/player/AGENTS.md`). Verificación: `npm test` en hogar (34) y en Player (264), aprobado; `npm run typecheck` en hogar y Player, aprobado; `check-context` y `check-ui`, aprobado; build, no ejecutado (servidores de desarrollo abiertos). En el navegador: en `/play/<clave>?mode=educator&escena=origen`, reiniciados dos dispositivos de prueba con menos de 2 s entre uno y otro, a los 2,6 s los dos vuelven a «Conectado · Escena 2 · Origen»; la gestión de Player abre con la sesión guardada; la app del hogar lee la dirección de Player. Sin probar en el navegador: el corte de red al abrir Player y al abrir el hogar (lo segundo lo cubre la prueba). Corrección de E6: `apps/educators/AGENTS.md` no habla de una variable de Player; ya dice que la dirección sale de la base.
- 2026-11-28 10:34 — Segunda respuesta de Luis (arriba, en «Pendientes y siguiente paso»). Leído para contestarle: la cuenta del hogar sí bloquea (5 PIN equivocados, 15 minutos; `0018_cuenta_del_hogar.sql:123-124`, `:191-193`, `:222-223`); las invitaciones de Admin, de donde sale S17; y el asistente, que asigna educadores sueltos o un grupo por sus miembros (`useWorkshopWizard.ts:312-317`). Documentación de Supabase consultada: Auth no bloquea una cuenta por contraseñas equivocadas, limita por IP (150 peticiones cada 5 minutos al endpoint de entrada, por defecto) y el «Password Verification Hook» es de los planes Team y Enterprise. Sin cambios de código en esta respuesta.
- 2026-11-28 11:27 — Luis: «trabaja la cuenta de los educadores y revisa esta parte de la aplicación del hogar… lo de los grupos lo discutimos luego porque es un poco más complejo de lo que parece». S1 pasa a la [tarea 027](027-cuentas-de-educadores.md), hecha hoy; con ella quedan corregidos en Educators S3, S9 y E4. La revisión de la cuenta del hogar queda como H10. A1 y A2 esperan a esa conversación.
- 2026-11-28 11:59 — H10, S3 y S9 corregidos: la cuenta del hogar pasó a Supabase Auth (tarea 027). S12 cambia: la sesión ya no dura un año ni `hogar_eliminar_cuenta` pide un token; el tope de `terminados` y `avance` sigue igual. S4 sigue: `enviar-codigo-hogar` manda correo a cualquier dirección, con el mismo freno por dirección.
- 2026-11-28 13:15 — Luis: «Confirma los cambios del árbol de trabajo». Commits en `master`, sin push: `118ea38` (P3), `9d564aa` (R6), `c70991b` (H1); S1, H10 y lo demás de las cuentas, en los de la tarea 027; D, en el commit de documentos.
- 2026-11-28 13:32 — Luis, tras analizar cómo entra una misma persona a las tres apps: «es de corregirlos». Corregidos S18 (la parte de la base), S19 y S20; S21 espera su decisión sobre PIN y contraseña, y con ella el «Olvidé mi contraseña» de Admin por código. Archivos: `supabase/migrations/0021_recuperacion_de_cuentas_compartidas.sql` (aplicada en local), `supabase/tests/database/05_recuperacion.test.sql` (5 pruebas más), `supabase/functions/canjear-invitacion/index.ts`, `apps/admin/app/composables/useAuth.ts`. Verificación: `supabase test db`, aprobado (501); `canjear-invitacion` probada contra Supabase local con una organización, una invitación y una cuenta a medias de prueba (borradas después): la termina, la confirma, le pone nombre al perfil y la deja de colaboradora. Sin probar en el navegador el cierre de sesión de Admin.
- 2026-11-28 14:09 — S21, lo que decidió Luis: la recuperación «se hará de forma normal… olvidé mi contraseña» en las tres apps públicas, sin enlace del titular («aunque una persona sea colaboradora única de la organización tampoco se le puede generar enlace»); el código de recuperar la clave y el de crear la cuenta del hogar, 15 minutos (las invitaciones, sus 7 días); y para escribir la clave, «una especie de switch» entre PIN y contraseña, con el PIN que «debe parecer que es un PIN» y no «un input abierto». Player, solo contraseña («solo yo y otro socio somos superadministradores»; «Player no es pública»). Validó la maqueta («no es algo tan profesional o bien definido») y pidió construir la pieza y enseñarla antes de llevarla a las demás. Hecho: en el kit, `UiPinInput`, `UiSecretInput`, `utils/secret.ts`, `useSecretKind`, su CSS y su fila en `DESIGN.md`; y puesta solo en la entrada de Educators (`pages/entrar.vue`, sin el botón «Usar Contraseña»). Verificación: `typecheck` de las cuatro apps y `npm test` de Educators (61), aprobado; `check-ui` y `check-context`, aprobado. En el navegador (`localhost:3002/entrar`): escribir (una letra no entra), borrar, pegar «246 810», el aviso con el PIN incompleto, un PIN equivocado, cambiar a contraseña (borra lo escrito, cambia el botón a «Olvidé Mi Contraseña» y se recuerda al recargar) y a 375 px de ancho sin desbordar. Falta: llevarla a Admin y al hogar y a las demás pantallas de Educators (invitación, PIN olvidado, cambiar PIN), «Olvidé mi contraseña» en Admin por código, quitar el enlace del titular (con él, 0021 y la decisión 009), el código a 15 minutos y la lámina del laboratorio del kit.
- 2026-11-28 14:23 — Luis: «espero que hayas tomado en cuenta que al momento que se acepta una invitación en admin o educadores también esté disponible el control para seleccionar si el usuario quiere establecer una contraseña o PIN y sería igual para la app del hogar al crear la cuenta». Hecho y registrado en la [tarea 027](027-cuentas-de-educadores.md): S18 y S21, con la [decisión 016](../docs/decisions/016-una-clave-y-olvide-mi-clave.md).
- 2026-11-29 — Los grupos de educadores, el A1 y el A2 se trabajan en la [tarea 028](028-asignaciones-de-los-talleres.md), con el modelo que aprobó Luis: cada taller tiene asignaciones (un educador, su lugar y su horario) y puede encargarse a un grupo. Con la `0022`, lo empezado ya no cambia de fecha (A1, en la base) y «realizado» es el mismo en las listas y en el reporte, con «Faltan N reportes» cuando faltan cierres (A2). Luis decide si los da por resueltos.
- 2026-12-01 07:50 — Finalizada por Luis («finalices todas las tareas abiertas»): las apps están en producción y lo que viene son correcciones, ajustes o mejoras, en tareas nuevas. Estado anterior: `haciendo`. Lo que quedaba en «Pendientes y siguiente paso» no se hizo aquí.
