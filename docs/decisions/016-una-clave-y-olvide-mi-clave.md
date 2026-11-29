# Una sola clave, PIN o contraseña, y «Olvidé mi clave» por correo

Fecha: 2026-11-28
Estado: aceptada
Sustituye a: la recuperación de la contraseña de la [decisión 009](009-acceso-admin-sin-correo.md) (el enlace que generaba el titular o soporte). Sigue a las decisiones [014](014-educadores-con-cuenta-y-por-invitacion.md) y [015](015-cuenta-del-hogar-en-supabase-auth.md).

## Contexto

Con una cuenta por persona para Admin, Educators y la app del hogar, la clave es una sola. Admin la llamaba «contraseña» y las otras dos «PIN»: a quien usa las tres le pedían en una app algo que no tenía con ese nombre. Y el enlace de recuperación de Admin, que generaba el titular, daba la cuenta entera: con él se entraba a Educators como esa persona en otra organización y a la app del hogar con los perfiles de sus hijos.

## Decisión

Luis, 2026-11-28:

- **Recuperar es «olvidé mi contraseña», como en cualquier sistema.** «Aunque una persona sea colaboradora única de la organización tampoco se le puede generar enlace de recuperación; la recuperación de contraseñas se hará de forma normal como se hace en los sistemas.» Desde las tres apps: «si yo intento recuperar diciendo olvidé mi contraseña, envíame un código de recuperación».
- **Dura 15 minutos**, el de recuperar y el de crear la cuenta del hogar (entonces un código; después, un enlace: abajo). Las invitaciones son otro enlace, con su propio tiempo.
- **PIN o contraseña, a elección, con un selector.** «Lo mejor quizás sea una especie de switch que le permita… decir quiero un PIN, usar PIN, quiero usar contraseña»; el PIN «debe parecer que es un PIN que está ingresando» y no «un input abierto como una contraseña común». En las tres apps públicas.
- **También al crear la clave:** «al momento que se acepta una invitación en admin o educadores también esté disponible el control para seleccionar si el usuario quiere establecer una contraseña o PIN, y sería igual para la app del hogar al crear la cuenta».
- **Player, solo contraseña:** «solo yo y otro socio somos superadministradores»; «Player no es pública».

Luis, el mismo día, al ver la pantalla del código (el código, el PIN y el PIN repetido: tres filas de casillas):

- **Un enlace, no un código que se copia:** «esto es horrible para una experiencia de usuario; para la aplicación del hogar en lugar de enviar un código lo mejor sería un enlace o algo que permita validar el correo, pero un código y tener esa clase de interfaz es horrible».
- **Repetir la clave sí, bien diseñado:** «pésima esa forma de ingresar 2 veces el PIN»; y después: «repetir una contraseña o un PIN es válido, porque se debe asegurar que lo ingresado en el primer campo es correcto; lo que pasa es hacer un mal diseño».
- **La cuenta del hogar sigue confirmando el correo.** Lo dudó («no sé si validar un correo para una cuenta en la aplicación del hogar sea necesario… quién va a querer hackear una cuenta de algo que no tiene valor») y, vistas las dos situaciones de abajo, decidió: «Sí, déjala».

## Cómo se implementa

- **El kit:** `UiSecretInput` para entrar (el selector «PIN / Contraseña» sobre el campo que toca; la contraseña, con su ojo) y `UiSecretCreate` para elegir la clave, que se escribe dos veces: el PIN en las mismas casillas («Tu PIN», «Repite tu PIN», «PIN confirmado»: en pantalla hay una sola fila) y la contraseña en dos campos. `UiPinInput` son las seis casillas; con ellos, `utils/secret.ts`, `useSecretKind` y `useCountdown`. Cada app abre en lo suyo (PIN en Educators y en la app del hogar, contraseña en Admin) y recuerda lo último usado en el dispositivo.
- **Dónde va:** entrar, crear la clave (aceptar una invitación en Admin o en Educators, crear la cuenta en casa), recuperarla y cambiarla ya dentro.
- **El enlace:** se escribe el correo, la pantalla dice «Revisa tu correo» y el correo trae un botón. `enviar-enlace-clave` (Admin y Educators, a `/clave` de la app que lo pide) y `enviar-enlace-hogar` (la app del hogar, a `/cuenta/clave`; además crea la cuenta) piden el enlace a Supabase Auth y lo arman con la dirección de la app que está en `configuraciones`, nunca con una que mande quien llama. La página elige la clave y, al guardarla, canjea el enlace (`verifyOtp` con `token_hash`): no al abrirla, para que una vista previa no lo gaste. Vale 15 minutos y una vez.
- **Abierto en otro navegador:** un iPhone con la app instalada abre el enlace en Safari, y también puede abrirse en otro dispositivo. La clave queda elegida ahí y con ella se entra donde se use la app.
- **La base:** migración `0021_olvide_mi_clave`: `clave_enlace_nuevo`, `hogar_enlace_nuevo`, `enlaces_de_correo`; fuera `recuperacion_autorizar` y la Edge Function `enlace-recuperacion`.

## Por qué la cuenta del hogar confirma el correo

La cuenta del hogar por sí sola no vale nada, pero es la misma que abre Admin y Educators:

- Sin confirmar, cualquiera crearía una cuenta con el correo de otra persona. Si a esa persona la acaban de invitar como administradora, quien creó la cuenta entra a Admin con ese correo y acepta la invitación desde la bandeja (la bandeja enseña las invitaciones al correo de la cuenta).
- Un correo mal escrito al crear la cuenta no se nota hasta que se olvida la clave: el enlace para recuperarla va a un correo que no es suyo.

Confirmarlo cuesta un toque en el correo. Quitarlo pediría impedir que una cuenta sin confirmar entre a Admin y a Educators.

## Consecuencias

- Que cualquiera pueda escribir un correo no le da nada: el enlace solo llega a ese correo y la clave sigue valiendo hasta que alguien lo use. Se cuida el buzón (un minuto entre dos enlaces y 5 por hora a un correo) y no se dice quién tiene cuenta.
- Soporte tampoco genera enlaces: quien pierde el acceso a su correo necesita una invitación a otro.
- La clave mínima de Supabase Auth son 6 caracteres sin requisitos, para todas las cuentas: una de Admin puede ser un PIN.
- En el teléfono, el PIN abre el teclado numérico y la contraseña el completo.
