# El educador tiene una cuenta y entra a cada organización por invitación

Fecha: 2026-11-28
Estado: aceptada
Sustituye a: en cómo entra el educador, la [decisión 005](005-base-nueva-y-acceso-educador.md) («sin Supabase Auth», el token propio y el bloqueo) y la [decisión 007](007-educador-hogar-y-ciclo-del-workshop.md) (el PIN que se elige con un código o enlace de Admin). Lo demás de las dos sigue vigente.

## Contexto

Cada organización daba de alta al educador con un correo, él elegía un PIN con el enlace de acceso y la base juntaba en una sesión todos los accesos del mismo correo que tuvieran el mismo PIN. La revisión del 2026-11-28 ([tarea 026](../../tasks/026-hallazgos-de-la-revision-general.md), S1) mostró que eso no prueba que sean la misma persona: quien operaba una organización podía dar de alta el correo de un educador de otra, ponerle un PIN y probar hasta ver sus talleres. Además, cinco PIN equivocados dejaban fuera a cualquiera durante 15 minutos.

## Decisión

Luis, 2026-11-28:

- **Una cuenta por persona, en Supabase Auth.** «El educador cree una cuenta normal autenticada en Supabase.» Se da de alta una sola vez y después acepta la invitación de cualquier organización.
- **Por invitación, como los administradores.** «El admin crea una invitación para un educador como hoy se crean las invitaciones para los admin, le llega el correo con esa invitación, con el edge function que se valida esa invitación se verifica si la cuenta existe o no y simplemente al aceptar la invitación se procede a establecer el PIN que sirve como contraseña o se pasa a la cuenta existente.» Nadie se registra solo: «un educador solo puede existir porque alguien lo invita».
- **El PIN se queda, y es de 6 dígitos.** «Un PIN es mucho más sencillo de recordar que contraseñas, especialmente para personas comunes»; «solo debe cumplir los requisitos de 6 dígitos».
- **Sin bloqueo de cuentas.** «¿Para qué quiero bloquear una cuenta?»; «es un grave error bloquear las cuentas, por eso es mejor dejar como lo maneja Supabase».
- **Admin no genera ni restablece accesos.** «El admin de una ORG no genera/restablece códigos de acceso sino que manda invitaciones.»
- **Con varias organizaciones**, sus talleres salen marcados con la suya.

## Cómo se implementa

Migración `0019_cuentas_de_educadores`, Edge Functions `crear-cuenta-educador` y `enviar-codigo-pin` (desde 0021, `enviar-enlace-clave`: un enlace en vez de un código, [decisión 016](016-una-clave-y-olvide-mi-clave.md)), Educators y Admin ([tarea 027](../../tasks/027-cuentas-de-educadores.md)):

- `educadores` sigue siendo el educador en una organización; `usuario_id` dice de qué cuenta es y se pone al aceptar. Fuera `educador_sesiones`, el PIN propio y su bloqueo.
- La invitación es el enlace de acceso de 0013 (`/acceso/<token>`): sale por correo, se puede copiar, vale una vez y vence a los 7 días. Sin cuenta, el educador elige su PIN y `crear-cuenta-educador` crea la cuenta; con cuenta, entra y acepta (`educador_aceptar_acceso`).
- Las funciones `educador_*` saben quién es por la sesión (`auth.uid()`), sin token.

Añadido al implementar, sin que Luis lo pidiera con esas palabras (se le contó el 2026-11-28 y no lo objetó):

- **Una invitación solo se acepta con su enlace**: no aparece sola dentro de la cuenta. El enlace se puede copiar desde Admin; si quien opera una organización lo abre y crea la cuenta de otro, solo ve los talleres de su propia organización.
- **El PIN olvidado se elige otra vez con un código que llega al correo** («Olvidé Mi PIN»), ya que Admin no lo restablece. Así también recupera su cuenta quien no la creó.
- **La misma cuenta entra a Admin y a Educators.** Quien ya entra a Admin usa en Educators esa contraseña («Usar Contraseña»).
- **Aceptada la invitación, el correo no se cambia desde Admin**: es el de la cuenta.

## Consecuencias

- Sin bloqueo, lo que frena los intentos es el límite de Supabase Auth por conexión. Un PIN de 6 dígitos concreto se puede adivinar con días de intentos seguidos; Luis lo acepta («ni datos críticos que se manejan aquí»).
- Cambiar el PIN cierra las demás sesiones de la cuenta, y una sesión ya no caduca a los 30 días.
- La contraseña mínima de Supabase Auth queda en 6 caracteres y sin requisitos, también para las cuentas de Admin.
- Los educadores que ya existían quedan con la invitación pendiente: hay que enviársela otra vez.
- La cuenta del hogar pasó al mismo modelo el mismo día ([decisión 015](015-cuenta-del-hogar-en-supabase-auth.md)).
- Las invitaciones de Admin siguen apareciendo solas dentro de la cuenta ([tarea 026](../../tasks/026-hallazgos-de-la-revision-general.md), S17): pendiente.
