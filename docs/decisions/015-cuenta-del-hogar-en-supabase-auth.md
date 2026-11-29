# La cuenta del hogar es una cuenta de Supabase Auth, sin bloqueo

Fecha: 2026-11-28
Estado: aceptada
Sustituye a: no aplica. Corrige cómo se implementó la cuenta del adulto de la [tarea 025](../../tasks/025-app-del-hogar.md) y sigue a la [decisión 014](014-educadores-con-cuenta-y-por-invitacion.md).

## Contexto

Luis pidió la cuenta del adulto el 2026-11-27 («Con la cuenta», «Sí, con PIN»). Se implementó «como Educators y sin Supabase Auth» (0018): una tabla de cuentas con su PIN, otra de sesiones con su token y un bloqueo de 15 minutos tras 5 PIN equivocados. Ni lo uno ni lo otro lo había pedido él.

## Decisión

Luis, 2026-11-28:

- «La cuenta del hogar sí pasa por Supabase, al menos es lo que yo pedí.»
- Sobre el bloqueo: «Yo no pedí esto… es un grave error bloquear las cuentas, por eso es mejor dejar como lo maneja Supabase.»
- El flujo: «en la casa no se necesita crear una cuenta para usar la aplicación, eso es opcional si se quieren guardar los perfiles en la BD y llevar los mismos a otros dispositivos… para crear la cuenta se ingresa el correo adrede, no como educadores que solo es por invitación, se recibe un código que ayuda a confirmar el correo y se usa para crear el PIN de acceso»; «el código anterior ya no es funcional porque ya se usó»; al registrarse «se deben migrar ya perfiles existentes».

## Cómo se implementa

Migración `0020_cuenta_del_hogar_en_auth`, la Edge Function `enviar-codigo-hogar` y la app del hogar. Desde la `0021` ([decisión 016](016-una-clave-y-olvide-mi-clave.md)), lo que llega al correo es un enlace y no un código, y la función se llama `enviar-enlace-hogar`; lo demás sigue igual:

- La cuenta, su PIN y su sesión son de Supabase Auth. La base solo guarda los perfiles de los niños (`hogar_perfiles`), de la cuenta.
- Al pedir el código, si el correo no tiene cuenta se crea sin confirmar; el código (de Auth) la confirma y vale una vez; después elige su PIN. Si no lo confirma en un día, se borra.
- Sin cuenta, todo sigue en el dispositivo. Al crear la cuenta, sus perfiles suben solos; al entrar en un dispositivo con perfiles que la cuenta no conoce, se pregunta (lo acordado el 2026-11-17).
- Se conserva el límite de envíos de 0018: un minuto entre dos códigos a un correo y 5 por hora. No bloquea ninguna cuenta: solo deja de salir correo.

## Consecuencias

- Es la misma cuenta que la de un educador o un administrador con ese correo: un educador que es padre usa su mismo PIN en las dos apps.
- «Eliminar» la cuenta desde el hogar la borra entera, salvo que también sea de un educador o entre a Admin: entonces se borra solo lo del hogar.
- El alta está cerrada para todo lo demás; quien crea cuentas del hogar es `enviar-codigo-hogar`.
- Cada cuenta nueva crea también una fila en `perfiles` (el perfil de Admin), sin acceso a nada.
- El código dura lo que diga Supabase Auth (*Email OTP Expiration*), no 15 minutos. Desde la `0021` son 15 minutos.
