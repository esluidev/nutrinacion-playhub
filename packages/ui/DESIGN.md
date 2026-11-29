# PlayHub UI Kit · dirección visual

Estado: v0.3.0. Es el paquete `@playhub/ui`, la fuente única de estilos de Admin, Player y Educators ([decisión 001](../../docs/decisions/001-ui-kit-compartido.md)): lima como acción principal, una sola forma en todo el producto y dos densidades que solo cambian tamaños (compacta para gestión y táctil para el runner y Educators). Sigue pendiente la revisión visual con Luis.

## Objetivo y alcance

Una biblioteca de UI para PlayHub, que puede llevar la marca Nutrinación y se reutiliza entre juegos y aplicaciones. Sirve a las tres audiencias del producto (4–8, 9–12, 13–17) con un solo sistema. Las referencias visuales se eligieron porque su estilo funciona para las tres edades. Comparte formas, jerarquías, color, tipografía y estados. Incluye indicadores de puntos, vidas y tiempo como interfaz. No define sus reglas de negocio, contenidos educativos, ilustraciones, objetos manipulables ni mecánicas de juego.

## Tokens

Los colores, radios, relieve, tamaños, textos y movimiento viven en `css/tokens.css`, organizados en cuatro capas: paleta → roles → tonos → escala. Los componentes solo leen tokens. Cualquier componente con color acepta `data-tone`. La guía completa está en `TOKENS.md`.

## Lenguaje visual

- Superficies claras sobre un fondo frío casi blanco.
- Lo que se pulsa tiene una cara frontal y una base inferior que expresa pulsación (3 px en compacta, 4 en táctil). Los campos y lo que contiene son planos (ver «Profundidad»). Los controles son rectángulos redondeados de 12 en todas las apps y densidades (cuadrados redondeados si solo llevan icono).
- Los botones usan `appearance: none` para evitar el bisel nativo del navegador. Los de color tienen borde de 0 px y no llevan brillo interior blanco. En la variante blanca, una silueta gris continua sostiene la cara blanca, separada 1 px arriba y a los lados (el mismo trazo de los contadores). La cara llega hasta abajo y deja que la sombra compartida dibuje una sola base (`--ph-depth`). Así se evita tanto apilar borde y relieve como cortar el contorno en las esquinas. Las dos capas comparten la misma forma en todos los tamaños.
- Sin degradados ni brillos: botones, medidores (barra, segmentos y aro de progreso), cintas y paneles usan color plano. Los botones conservan su base de 4 px.
- Cada color dice algo (ver «Roles de color»): noche para estructura y texto; los tonos vivos para significados concretos.
- Texto oscuro sobre colores vivos; blanco sobre azul noche.
- Iconos funcionales de trazo redondo en una caja de 24 × 24. Símbolos de contadores con color y volumen ligero; estrella y corazón con siluetas curvas y puntas redondeadas.
- Nunito variable: 600 para texto, 800 para etiquetas y 900 para títulos y acciones.
- Forma, la misma en Admin, Player y Educators: botones, campos, desplegables, filtros, pestañas y navegación, 12; contadores, avisos y horas, 14; tarjetas, paneles, tablas y bandejas, 16; ventanas, 20; las cartas del tablero del player, 26 (`--radius-board`). Solo es redondo lo que lo es por naturaleza: puntos, interruptores, barras de progreso y burbujas de contador. Todo control de una línea ocupa la misma altura, `--ph-control` más la base (43 en compacta, 52 en táctil): el botón la reparte en cara y base, y el campo la ocupa entera con su borde. Así campos, desplegables, buscador y botones se alinean al píxel, arriba y abajo.
- Separaciones en múltiplos de 4 px. Altura principal de botón: 40 px en densidad compacta y 48 en táctil.

Los colores son una adaptación visual del logo suministrado, no una extracción certificada ni una guía de marca ya aprobada. Cielo y uva son acentos secundarios. Los tonos de éxito, aviso y error tienen funciones semánticas separadas del color de marca.

## Profundidad

Un solo lenguaje de relieve en todas las apps, decidido por el papel de la pieza y aplicado en el kit (las apps no lo cambian). La base inferior mide `--ph-depth`: 3 px en compacta y 4 en táctil.

| Capa | Qué es | Cómo se ve |
| --- | --- | --- |
| Control | Botón (cualquier tono), filtro, grupo de controles (`ui-group`) y pestañas (`ui-tabs`). También las tarjetas que se pulsan o se eligen (`ui-panel-interactive`, `select-card`) y las piezas de la barra del reproductor | Cara de `--ph-control` y base debajo (`--color-depth` en los blancos, con contorno de 1 px; `--tone-edge` en los de color). Las pestañas son un carril gris con base; la activa es la cara blanca con su contorno |
| Campo | Campo, área de texto, buscador y desplegable, en un formulario o en una barra | Plano: blanco, borde de 2 px `line`, sin sombra. Mide `--ph-control` más la base: ocupa con su borde la misma altura que un botón con su base. Al enfocarlo, el borde toma el tono con su halo |
| Superficie | Lo que contiene o informa: panel, tabla, tarjeta informativa, cifra, bandeja (`ui-tray`) | Plana: cara blanca (gris la bandeja) y borde `line` |
| Estructura | La cabecera (`ui-appbar`) y la barra lateral | Plana. Dentro, los controles van sin base y no se mueven al pulsar; sus campos miden `--ph-control`. La cabecera es la misma en las tres apps: 60 de alto y densidad `compact`, también en Educators |
| Marca | Lo actual dentro de un conjunto: pestaña activa, página actual, opción elegida, lugar de la navegación, día de hoy | Se marca con color, sin base propia |
| Flotante | Menú, aviso, ventana | Sombra difusa (`--shadow-float`, `--shadow-dialog`), sin base |

Reglas:

- Todo control de una línea ocupa la misma altura. Lo que se pulsa la reparte en cara y base. El campo, plano, la ocupa entera con su borde. En una fila, botones, filtros, pestañas, campos, desplegables y buscador empiezan y terminan en el mismo píxel, se alineen arriba, al centro o abajo. El campo conserva una caja de `--ph-control` con un margen negativo, igual que el botón, cuya base cuelga fuera de su caja.
- Un campo no lleva sombra: con base parecería una tarjeta.
- Lo que contiene va plano, aunque sea blanco. Una tarjeta solo lleva base si se pulsa o se elige entera.
- La excepción es el hueco discontinuo para agregar (`ui-slot`): es un espacio vacío, no una pieza.
- Una tecla dentro de otra baja sola: al pulsar «Editar» en una tarjeta clicable, la tarjeta no se hunde.
- Una sola base por pieza: nada de sombras extra debajo.
- El tablero de juego tiene su material, con sus medidas y colores en `PLAYER-DESIGN.md`. Sus piezas (tarjetas, tarjetas con escenario, fichas y huecos) son la excepción a la base: aunque se pulsan, van planas, sin base ni sombra, con una sola forma (`--radius-board`, 26) y el contorno suave del kit; nunca un contorno oscuro. La cara dice qué es la pieza (blanca, o el tinte más suave de su tono) y el borde, su estado: quieta, activa (cielo, la selección) y resuelta (apagada, sin marca). Ninguna pieza respira para invitar: lo que se puede hacer lo demuestra la mano del runner. Los huecos donde caen las fichas son arena plana, sin contorno, y las fichas miden lo mismo que ellos. En el escenario, cálido, no van los grises `night` de la consola: se leen azules. La tapa de una carta va en el tono de su carta. La cinta (`ribbon`) es una ilustración.
- Las sombras de Tailwind (`shadow-sm`, `shadow-md`…), los anillos (`ring-*`) y los radios sueltos no forman parte del lenguaje. `scripts/check-ui.mjs` los rechaza en las vistas.

## Roles de color

El color comunica. Una vista se entiende por sus colores sin leer: qué es la acción, qué es hoy, qué viene, qué falta. Los tonos se aplican con `data-tone` (o `data-area`) y los componentes del kit; las vistas no escriben pasos de paleta (`bg-lime-400`, `text-night-600`).

| Tono | Significa | Ejemplos |
| --- | --- | --- |
| `lime` | La acción principal de la vista (una por vista) y lo correcto, completado o cerrado | «Nuevo taller», «Abrir el taller», estado «Cerrado» o «Completado», progreso, interruptor activo, lugar actual de la navegación (en tinte) |
| `sun` | Hoy, ahora, acento y celebración | Estado «Hoy», día actual del calendario, la hora de una sesión de alimentación, reintento amable |
| `sky` | Lo próximo, información y selección | Estado «Próximo» o «Programado», avisos informativos, enlaces |
| `coral` | Salir, cancelar o lo que falta | «Falta el cierre», «Cancelado», eliminar, cerrar sesión |
| `grape` | Novedad | Invitaciones nuevas, contenido recién publicado |
| `rose` | Cuidado | Avisos sobre bienestar, salud emocional |
| `night` | Estructura | Texto, filtro activo, página actual |
| `neutral` | Acción secundaria | «Cancelar», «Hoy» en el calendario, acciones de tabla |

- Estados de una sesión (`UI_SESSION_TONES`, igual en Admin y Educators): hoy → sol; próximo o programado → cielo; falta el cierre → coral; cerrado o completado → lima; borrador → neutro; cancelado → coral.
- Estado de publicación de un storyboard (`UI_PUBLICATION_TONES`, igual en Admin y Player): publicado → lima; en revisión → sol; archivado → coral; borrador → neutro.
- Áreas educativas (`data-area`, `UI_AREA_TONES`): alimentación → sol; actividad física → cielo; cuidado personal → uva; salud emocional → rosa. Tiñen la hora, el símbolo y el acento de lo que pertenece a esa área.
- La navegación marca el lugar actual con un tinte claro de lima (`--nav-current`, entre `tint` y `tint-edge`), texto en tinta e icono en lima (`ui-nav-item`), igual en las tres apps. Es un tinte, nunca el relleno de la acción principal.
- Una franja que va de lado a lado de un panel (barra de datos, pie de panel, cabecera de un calendario) es blanca y se separa con `border-line`. En el color de la página (`canvas`) toca la página por los bordes, se funde con ella y parece fuera del panel. Una caja rodeada de blanco (el código para unirse, el enlace de una invitación, la guía de una escena) sí puede ir en `canvas`: no toca la página.
- Las personas y lo que no tiene significado propio (grupos, organizaciones) llevan un tono estable que sale de su nombre (`UiAvatar`, `uiToneFor`): cielo, uva, rosa o coral, nunca lima ni sol.
- Acciones de fila en tablas y listas: botones neutros, pequeños y solo icono, también eliminar; el coral queda para la confirmación (`UiConfirmDialog`).
- Eliminar en una ficha (una página de detalle o su panel): en el menú ⋮ de la cabecera, al final, separado por una línea y en coral (`ui-option` con `data-tone="coral"`; en Admin, `MenuAcciones`), y su confirmación también en coral. Nunca un botón de eliminar neutro suelto en la página. Si hoy no cabe, se ve deshabilitado y el menú dice por qué.
- En una tabla, cada fila lleva sus dos botones, blancos (neutros) como toda acción de tabla: editar (el lápiz, siempre a la vista aunque la fila también se pulse) y eliminar (la papelera, con su confirmación en coral). El estado (activo o inactivo) se cambia dentro de la edición, con su interruptor; nunca un botón «Desactivar» en la fila. La papelera está siempre activa: si lo que se quiere eliminar tiene talleres relacionados (o alguna regla lo impide), la confirmación lo dice y su botón queda inactivo (`disabled` de `UiConfirmDialog`). Lo fijo (la audiencia «Público general» de cada organización) solo se edita.
- Una página con pestañas (Educadores y Grupos, Lugares y Comunidades) lleva la misma barra en todas: el mismo buscador, con el mismo texto, y los mismos filtros, que sirven para todas. Al cambiar de pestaña cambia la tabla, nunca la barra; un filtro que solo sirve en una pestaña se quita.
- Sin párrafos que explican qué es algo, en páginas, pestañas ni diálogos: basta el título, la descripción de una línea de la cabecera y, en un campo, una ayuda de una frase. Si algo no se entiende, se nombra mejor o se dice en la fila («Ahora en El Tejar»).
- Ancho de página: las listas, los detalles (taller, jornada, programa) y el reporte usan el ancho del layout (en Admin, hasta 1440 px, y en pantallas más anchas centrado con márgenes a los lados); ninguna pone su propio tope, para que el borde del contenido no se mueva al pasar de una a otra. Solo los formularios de una columna (alta o edición de algo pequeño, «Nuevo Taller») van más estrechos y centrados. Dentro, el responsive reparte en columnas según el ancho, nunca con desplazamiento lateral.
- La cabecera de una ficha lleva sus acciones en la misma línea que el nombre: un hueco vacío a la derecha del nombre, con los botones debajo, se ve mal. Lo que se usa poco (editar los datos) va al menú ⋮, encima de eliminar. Si en una pantalla mediana aun así no caben, las secundarias también pasan al ⋮ y junto al nombre quedan la acción principal y el ⋮; se decide por el ancho real de la cabecera, no por el de la ventana (con el menú lateral abierto o plegado; en Admin, `useAncho`). El nombre se queda con al menos 320 px (`basis-80`). Solo en el teléfono, la principal y el ⋮ bajan a la línea siguiente (`ui-page-header-actions` hace wrap) en lugar de empujar la página.
- Toda confirmación, aviso o pregunta va en un diálogo del kit (`UiConfirmDialog`, `UiDialog`) o en un toast; nunca `confirm`, `alert` ni `prompt` del navegador. En una confirmación, el título es el verbo («Eliminar», «Dar de baja», «Reiniciar») y la pregunta va en el texto («¿Eliminar a Ana? …»), nunca en el título (Luis, 2026-11-26). Si algo impide la acción, el diálogo lo explica y el botón queda desactivado (`disabled`). `scripts/check-ui.mjs` lo comprueba.
- El foco, la selección del texto y los interruptores usan lima porque es el tono por defecto del kit.

## Navegación

- Nada de enlaces de vuelta encima del título («← Storyboards», «← Talleres»): ensucian la cabecera de cada página y duplican lo que ya hace la app. Se vuelve con la navegación de la app (barra lateral, migas de la cabecera, el logo) o con el botón atrás del sistema.
- Una página de error o vacía («no encontrado») sí lleva una acción para salir, dentro del estado vacío (`UiEmptyState`).
- Moverse entre elementos hermanos (escena anterior/siguiente, semana anterior/siguiente) no es volver: va en un `ui-group` o en la barra de la vista.

## Familias

| Familia | Contrato inicial |
| --- | --- |
| Botón | Texto opcional solo si hay nombre accesible; icono opcional; cualquier tono (`lime` principal, `sun` acento, `neutral` secundario, `night` contraste, `coral`, `sky`, `grape`, `rose`); tamaños pequeño, normal y grande. |
| Botón de icono | Caja circular, etiqueta accesible y estado de pulsación. |
| Tarjeta | Informativa (plana), clicable entera (`ui-panel-interactive`, tecla) o seleccionable (`select-card`, tecla); la selección usa borde y marca además de color. |
| Título/cinta | Título neutro como base; cinta decorativa reservada para momentos especiales. |
| Contador | Símbolo + etiqueta + valor; máximo y acciones opcionales; cifras tabulares. |
| Progreso | Lineal continuo, segmentado y circular con valor accesible; carga indeterminada diferenciada. |
| Navegación | Pestañas con panel asociado y teclado, menú de selección y paginación con límites. El menú de un desplegable (`UiSelect`) se abre donde cabe: hacia la izquierda si a la derecha se sale de la ventana y hacia arriba si abajo no cabe. Nunca asoma fuera ni abre el desplazamiento de la página. Si es un filtro de barra (`toolbar`), su menú lleva arriba la leyenda de lo que filtra, su prefijo («Categoría», «Estado»). Sus opciones pueden ir en grupos (`group`), cada uno bajo la misma leyenda («Programas», «Jornadas»). Con más de 10 opciones (o `searchable`), el menú lleva arriba un buscador que se queda fijo al desplazarse: se escribe, sin importar acentos ni mayúsculas, y se elige con las flechas y Enter; las opciones fijas (`pinned`: «Nuevo lugar…», «Sin programa») se ven siempre. Para elegir entre cientos (storyboards, educadores), el diálogo ancho (`UiDialog size="xl"`, hasta 960 px), hecho como un panel: cabecera (el título y cerrar), cuerpo y pie, cada uno separado por la línea del panel, y el cuerpo se desplaza si la ventana no alcanza. En el cuerpo, el filtro a la izquierda y el buscador a la derecha, como en las páginas; tarjetas compactas en 3 columnas que se marcan (`select-card`, en cielo); de 9 en 9 con `UiPagination`; y el pie como el de una página: a la izquierda lo elegido y a la derecha «Cancelar» y «Elegir…», del tamaño de su texto (no en dos mitades, que en 960 px serían botones enormes): nada cambia hasta confirmar. Las pestañas (`ui-tabs`) son un carril gris con base, del alto y el radio de un control. No tienen margen interior: cada pestaña llena el carril con la altura, el radio y la letra de los controles. Las inactivas conservan el gris del carril; la activa es la cara blanca con el contorno de 1 px de las piezas blancas. Las ajustadas (`fit`) miden lo que su texto y nunca se salen de su sitio: en el teléfono se estrechan y, si aun así no caben, el texto pasa a dos líneas dentro del control. |
| Ventana | `dialog` nativo, título, contenido y acciones. El cierre devuelve el foco al disparador. |
| Campo | Etiqueta persistente, ayuda asociada, validación y mensaje de error. |
| Preferencias | Selector, checkbox, radio, switch y rango; etiquetas visibles o accesibles. |
| Aviso | Color + icono + texto; `data-tone` success, info, warning o danger. |
| Símbolo | `ui-symbol`: cuadro con tinte y pictograma, en cualquier tono; tamaños sm, normal y lg. |
| Etiqueta y punto | `badge` y `ui-dot` en cualquier tono. |
| Grupo | `ui-group`: controles unidos que actúan como uno (paso de fechas). Una tecla, alto de control. |
| Bandeja y hueco | `ui-tray`: columna plana que aloja tarjetas (días del planner); `data-tone` la tiñe. Si la bandeja va detrás de varias filas (la semana del planner: su fecha, las jornadas que la cruzan y sus tarjetas), las tarjetas van en `ui-tray-stack`, con el relleno y la separación de la bandeja y sin fondo propio. `ui-slot`: hueco discontinuo para agregar, gris un paso más oscuro que la bandeja. |
| Día y hora | `ui-day` (hoy con `aria-current="date"`, en sol) y `ui-time` (hora de una sesión con el tono de su área o estado). |
| Navegación | `ui-nav-item` para barras laterales y pestañas superiores; el actual con `aria-current="page"`. |
| Menú de la cuenta | `UiUserMenu`: el mismo en Admin, Player, Educators y la app del hogar (botón de contorno con avatar, nombre y un dato; identidad, opciones de la app y «Cerrar sesión» en coral). Con `detail-in-menu-only` (Educators), el dato va solo dentro y el nombre lleva la letra de los botones de al lado. |
| Entrada | `UiAuthShell`: la misma en Admin, Player y Educators. El logo con el nombre de la app y una tarjeta: título «Entra con tu correo», una línea con lo propio de la app, los campos (sin marcadores de posición ni asteriscos) y «Entrar». Siempre en densidad `touch`, con campos y botón del tamaño normal (48; en `lg` los campos quedan grandes para sus etiquetas): mide igual en las tres, y sus enlaces (invitación, recuperación) se abren casi siempre en el teléfono. |
| Clave | La clave de una cuenta es una sola y puede ser un PIN de 6 dígitos o una contraseña (`utils/secret.ts`). **Para entrar, `UiSecretInput`:** arriba, un selector (`UiTabs`) dice cuál se escribe, siempre a la vista; debajo, el campo que le toca. Cada app abre en lo suyo y recuerda lo último usado en el dispositivo (`useSecretKind`): PIN en Educators y en la app del hogar, contraseña en Admin. El PIN es `UiPinInput`: una casilla por dígito, del alto de un campo, con un punto por dígito escrito y la que toca marcada como un campo con el foco; se escribe en un solo campo real puesto encima, así que el teclado numérico, pegar el PIN entero (con espacios o guiones), borrar y el autocompletado son los del navegador. La contraseña lleva su ojo para verla (`field-with-action`, `field-action`). Entre el selector y su campo hay el mismo aire que entre dos campos (20 px), nunca menos. **Para elegirla, `UiSecretCreate`:** el mismo selector y la clave escrita dos veces, para asegurar que la primera se escribió bien. El PIN se repite en las mismas casillas: «Tu PIN», al completarlo se vacían y piden «Repite tu PIN», y si coincide quedan en lima («PIN confirmado», `ok`); si no, avisa y se empieza de nuevo. La contraseña son dos campos. **Poco texto y con aire** (Luis, 2026-11-28: «tanto texto… el UI no respira»): lo que hay que saber de cada campo de contraseña va dentro de él, en su marcador («Mínimo 6 caracteres», «Repite la contraseña»), sin etiqueta ni línea de ayuda; las casillas solo llevan su título; el selector queda a 24 px de lo de debajo, los dos campos a 20 px uno del otro y la acción principal, con aire antes. `v-model` es la clave ya confirmada y `check()` dice, antes de guardar, si está y qué falta. **En una pantalla va un solo grupo de casillas:** nunca un código, un PIN y otro PIN juntos; lo que llega al correo es un enlace con su botón, no un código que se copia, y la pantalla que lo pide dice «Revisa tu correo» con «Reenviar», que cuenta un minuto (`useCountdown`); un enlace es «válido durante 15 minutos» o «ya no es válido», nunca «vale». Con error, todas las casillas como un campo con error. |
| Selector con símbolo | `ui-picker`: símbolo y dos líneas (contexto, organización); un paso más alto que un campo, con el mismo espacio alrededor del símbolo. |
| Portada | `ui-cover`: superficie grande teñida por su tono o área, más suave que un tinte. |
| Avatar y cifra | `UiAvatar` (iniciales, tono estable) y `ui-stat` (cifra y etiqueta sobre un panel). |
| Feedback de actividad | `ui-feedback` con `data-kind` selection, success, retry o complete. |

## Estados y movimiento

Normal, hover, pulsado, foco, seleccionado, deshabilitado y error según el componente. La pulsación baja 3 px y reduce la profundidad. Las transiciones duran 160 ms; el progreso 350 ms. El movimiento puede desactivarse y respeta `prefers-reduced-motion`.

Los listones separan la cara frontal, las colas traseras y los pliegues. El foco de los botones conserva su cara limpia y su relieve: añade un halo difuminado de su mismo color y una pequeña marca centrada sobre el botón, sin marcos interiores ni aros exteriores. La marca mantiene una señal definida además del halo. La muestra y el foco real de teclado comparten la misma regla; la pulsación sigue reduciendo el relieve. En el modo de colores forzados del sistema se utiliza un contorno con el color de resaltado del usuario.

Los ejemplos de foco y pulsación en Fundamentos son muestras no interactivas. Los botones deshabilitados usan `disabled` real. Los switches comunican `aria-checked`; las selecciones usan `aria-pressed` o `aria-selected` según el patrón.

## Variantes para barras de controles

`counter-compact` conserva la familia del contador con altura de 48 px, iconos de 28 px y valor en una línea. La etiqueta continúa disponible para lectores de pantalla. Se alinea con el botón estándar de 48 px sin dominarlo. `progress-track-lg` amplía la barra a 24 px para acompañar esos controles. Ambas variantes se muestran en la biblioteca y se reutilizan en el reproductor.

## Dos densidades, tres audiencias

El kit tiene dos densidades (ver `TOKENS.md`): `compact` para las apps de gestión, con ratón, y `touch` para el runner, Educators y la entrada de las tres apps (`UiAuthShell`), en teléfonos y tabletas. Solo cambian medidas (alto de control, iconos, relieve, separaciones); la forma y el color son los mismos. No cambia por audiencia: lo que distingue a cada edición (voz, ejemplos, qué se celebra) vive en el storyboard, no en el kit.

## Responsive

La lámina organiza familias en dos columnas en pantallas amplias, pasa a una columna por debajo de 1280 px y oculta la navegación lateral por debajo de 1024 px. Los filtros y el buscador permanecen disponibles en móvil. Los componentes mantienen su área de interacción y permiten ajustar el texto.

## Instalar la app

Las tres apps se instalan como apps (PWA, [tarea 024](../../tasks/024-apps-instalables.md)): la capa carga `@vite-pwa/nuxt` y cada app pide su configuración con `pwaDeLaApp` (`pwa.ts`). Los iconos son el isotipo, iguales en las tres (`public/ui/app/`).

- **Instalar es un toque, o nada.** «Instalar app» va en el menú de la cuenta solo donde el navegador la instala con su ventana (Android, Chrome y Edge; `useInstalarApp`) y mientras no esté instalada, y al pulsarlo instala. Sin tarjetas de invitación ni diálogos con instrucciones: un botón «Instalar» que abría los pasos no instalaba nada (Luis, 2026-11-27). Donde no hay ventana (iPhone y iPad), no se ofrece. El aviso que el navegador pondría por su cuenta nunca sale.
- **Actualizar sin cortar.** La versión nueva se descarga sola y espera: un aviso (`useActualizacionApp`) con «Actualizar», que se queda hasta que se elige; nunca durante un taller en curso ni en el runner. La acción de un aviso es un botón, no un enlace.
- **En una pantalla táctil, los campos van a 16 px** como mínimo: con menos, iOS acerca la página al escribir.

## Para la siguiente revisión

Validar con Luis la intensidad del relieve, la paleta, el tamaño de los controles y el nivel de decoración. Esta lámina es un prototipo de diseño y comportamiento; no declara completada una auditoría de accesibilidad ni una biblioteca lista para integrar sin adaptación.
