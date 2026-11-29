-- 0021: «Olvidé mi clave» con un enlace al correo en las tres apps públicas, y fuera el enlace del titular.
--
-- Desde 0019 y 0020 una misma cuenta sirve para Admin, Educators y la app del hogar, con una sola clave (un PIN de 6
-- dígitos o una contraseña). En Admin, la clave olvidada se recuperaba con un enlace que generaba el titular de la
-- organización o soporte y que se compartía a mano (0010, decisión 009). Con una sola cuenta eso ya no sirve: quien
-- abre ese enlace elige la clave de la cuenta entera, y con ella entra a Educators como esa persona en otra
-- organización y a la app del hogar con los perfiles de sus hijos.
--
-- Luis, 2026-11-28: «aunque una persona sea colaboradora única de la organización tampoco se le puede generar enlace
-- de recuperación; la recuperación de contraseñas se hará de forma normal como se hace en los sistemas… olvidé mi
-- contraseña». Y, al ver la pantalla del código: «en lugar de enviar un código lo mejor sería un enlace… un código y
-- tener esa clase de interfaz es horrible». En las tres apps: se escribe el correo, llega un enlace y, al abrirlo, se
-- elige la clave nueva. La cuenta del hogar se crea igual (0020): con su enlace.
--   · El enlace lo pide a Auth la Edge Function (`generateLink`, tipo `recovery`) y solo llega al correo de la cuenta.
--     Que cualquiera pueda escribir un correo no le da nada: la clave sigue valiendo hasta que alguien use el enlace.
--   · Lleva a la dirección de la app que está en `configuraciones`, nunca a una que mande quien lo pide.
--   · No dice quién tiene cuenta: la respuesta es la misma exista o no el correo.
--   · No llena el buzón de nadie: un minuto entre dos enlaces a un correo y 5 por hora (`enlaces_de_correo`, la tabla
--     de 0020 con su nombre nuevo), los mismos para crear la cuenta del hogar.
--   · El enlace dura 15 minutos y vale una vez (`otp_expiry` en `config.toml`; en la nube, Email OTP Expiration =
--     900). Las 24 horas de antes eran para el enlace del titular. Las invitaciones son otro enlace, de 7 días.
--
--   clave_enlace_nuevo(correo)  → solo `enviar-enlace-clave` (service_role): { existe, espera }
--   hogar_enlace_nuevo(correo)  → solo `enviar-enlace-hogar` (service_role): { ok, existe, tiene_pin } | { ok: false, error }
--
-- Se van `recuperacion_autorizar` (0010), `educador_cuenta_para_codigo` (0019), que solo mandaba un código a
-- educadores, y `hogar_codigo_nuevo` (0020), que vuelve con su nombre nuevo.

drop function recuperacion_autorizar(text);
drop function educador_cuenta_para_codigo(text);
drop function hogar_codigo_nuevo(text);

-- ═════════════════════════════════════════════════════════════════════════════
-- CUÁNDO PUEDE SALIR UN ENLACE (interna)
-- ═════════════════════════════════════════════════════════════════════════════
-- La cuenta de envíos a cada correo, de 0020: ya no son códigos.
alter table codigos_de_correo rename to enlaces_de_correo;
alter index codigos_de_correo_pkey rename to enlaces_de_correo_pkey;

-- Un minuto entre dos enlaces a un correo y 5 por hora. Si puede salir, lo anota. No bloquea ninguna cuenta: solo deja
-- de salir correo.
create function enlace_puede_salir(p_correo text)
returns boolean
language plpgsql security definer set search_path = public
as $$
declare
  v_envios enlaces_de_correo;
begin
  delete from enlaces_de_correo where ultimo < now() - interval '1 day';

  insert into enlaces_de_correo (correo, ultimo, desde, enviados)
  values (p_correo, '-infinity', now(), 0)
  on conflict (correo) do nothing;
  select * into v_envios from enlaces_de_correo where correo = p_correo for update;

  if v_envios.ultimo > now() - interval '1 minute'
     or (v_envios.desde > now() - interval '1 hour' and v_envios.enviados >= 5) then
    return false;
  end if;

  update enlaces_de_correo
     set ultimo = now(),
         desde = case when desde > now() - interval '1 hour' then desde else now() end,
         enviados = case when desde > now() - interval '1 hour' then enviados + 1 else 1 end
   where correo = p_correo;
  return true;
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- EL ENLACE PARA ELEGIR UNA CLAVE NUEVA (solo la Edge Function)
-- ═════════════════════════════════════════════════════════════════════════════
-- Si ese correo tiene cuenta (de Admin, de un educador o de una familia: es la misma) y si toca esperar. A un correo
-- sin cuenta no se le manda nada ni se le cuenta ningún envío. Una cuenta del hogar a medio crear todavía no es una
-- cuenta: su enlace es el de crearla (`hogar_enlace_nuevo`).
create function clave_enlace_nuevo(p_correo text)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_correo text := lower(trim(coalesce(p_correo, '')));
begin
  if usuario_de_correo(v_correo) is null then
    return jsonb_build_object('existe', false, 'espera', false);
  end if;
  return jsonb_build_object('existe', true, 'espera', not enlace_puede_salir(v_correo));
end;
$$;

-- El enlace de la cuenta del hogar (como `hogar_codigo_nuevo` de 0020), con el mismo conteo.
create function hogar_enlace_nuevo(p_correo text)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_correo text := lower(trim(coalesce(p_correo, '')));
begin
  if char_length(v_correo) > 254 or v_correo !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('ok', false, 'error', 'correo');
  end if;

  -- La cuenta del hogar que nunca abrió su enlace en un día.
  delete from auth.users
   where email_confirmed_at is null and raw_app_meta_data->>'origen' = 'hogar' and created_at < now() - interval '1 day';

  if not enlace_puede_salir(v_correo) then
    return jsonb_build_object('ok', false, 'error', 'espera');
  end if;

  return jsonb_build_object(
    'ok', true,
    'existe', exists (select 1 from auth.users where lower(email) = v_correo),
    'tiene_pin', usuario_de_correo(v_correo) is not null);
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS CORREOS DEL ENLACE
-- ═════════════════════════════════════════════════════════════════════════════
-- Cada uno lleva su botón (`cta_label`); el enlace lo pone la Edge Function. El de la clave es uno solo para Admin y
-- Educators: la clave es de la cuenta, no de la app.
update plantillas_correo
   set clave = 'enlace_clave',
       nombre = 'Enlace para elegir una clave nueva',
       asunto = '{"es":"Elige tu PIN o tu contraseña de Nutrinación","en":"Choose your Nutrinación PIN or password"}',
       cuerpo = '{"es":"Hola:\n\nAbre el enlace para elegir tu PIN o tu contraseña.\n\nVence en 15 minutos. La que tienes sigue valiendo hasta que elijas otra. Si no lo pediste, ignora este correo.","en":"Hello:\n\nOpen the link to choose your PIN or your password.\n\nIt expires in 15 minutes. Your current one keeps working until you choose another. If you did not ask for it, ignore this email."}',
       cta_label = '{"es":"Elegir PIN o Contraseña","en":"Choose PIN or Password"}'
 where clave = 'codigo_pin_educador';

update plantillas_correo
   set clave = 'enlace_hogar',
       nombre = 'Enlace para crear la cuenta del hogar',
       asunto = '{"es":"Crea tu cuenta de Nutrinación Play","en":"Create your Nutrinación Play account"}',
       cuerpo = '{"es":"Hola:\n\nAbre el enlace para crear tu cuenta y elegir tu PIN o tu contraseña.\n\nVence en 15 minutos. Si no lo pediste, ignora este correo.","en":"Hello:\n\nOpen the link to create your account and choose your PIN or your password.\n\nIt expires in 15 minutes. If you did not ask for it, ignore this email."}',
       cta_label = '{"es":"Crear Mi Cuenta","en":"Create My Account"}'
 where clave = 'codigo_hogar';

update plantillas_correo
   set clave = 'enlace_hogar_clave',
       nombre = 'Enlace para elegir otra clave de la cuenta del hogar',
       asunto = '{"es":"Elige tu PIN o tu contraseña de Nutrinación Play","en":"Choose your Nutrinación Play PIN or password"}',
       cuerpo = '{"es":"Hola:\n\nAbre el enlace para elegir tu PIN o tu contraseña.\n\nVence en 15 minutos. La que tienes sigue valiendo hasta que elijas otra. Si no lo pediste, ignora este correo.","en":"Hello:\n\nOpen the link to choose your PIN or your password.\n\nIt expires in 15 minutes. Your current one keeps working until you choose another. If you did not ask for it, ignore this email."}',
       cta_label = '{"es":"Elegir PIN o Contraseña","en":"Choose PIN or Password"}'
 where clave = 'codigo_hogar_pin';

-- ═════════════════════════════════════════════════════════════════════════════
-- PERMISOS DE EJECUCIÓN
-- ═════════════════════════════════════════════════════════════════════════════
revoke all on function enlace_puede_salir(text) from public, anon, authenticated;
revoke all on function clave_enlace_nuevo(text), hogar_enlace_nuevo(text) from public, anon, authenticated;
grant execute on function clave_enlace_nuevo(text), hogar_enlace_nuevo(text) to service_role;
-- `canjear-invitacion` pregunta con ella si un correo ya tiene cuenta (haber confirmado el correo, 0020).
grant execute on function usuario_de_correo(text) to service_role;
