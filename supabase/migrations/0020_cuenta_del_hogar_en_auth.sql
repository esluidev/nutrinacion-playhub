-- 0020: la cuenta del adulto en la app del hogar es una cuenta de Supabase Auth (Luis, 2026-11-28).
--
-- La 0018 la hizo «como Educators y sin Supabase Auth»: una tabla de cuentas con su PIN, otra de sesiones con su token y
-- un bloqueo de 15 minutos tras 5 PIN equivocados. Luis no pidió ni lo uno ni lo otro («la cuenta del hogar sí pasa por
-- Supabase, al menos es lo que yo pedí»; «yo no pedí esto», el bloqueo). El flujo que pidió no cambia:
--   · Sin cuenta, la app se usa entera: los perfiles y lo jugado viven en el dispositivo.
--   · Crear la cuenta es opcional y lo hace el adulto por su cuenta (a diferencia del educador, que solo entra por
--     invitación, 0019): escribe su correo, recibe un código de 6 dígitos que lo confirma y elige su PIN de 6 dígitos.
--     El código vale una vez. Al crearla, los perfiles del dispositivo suben a ella.
--   · El mismo código sirve para elegir un PIN nuevo si lo olvidó.
--
-- Ahora la cuenta es de Supabase Auth, la misma que la de un educador o un administrador si usan el mismo correo: el
-- correo y, de contraseña, el PIN. Sin bloqueo por intentos: queda el límite de Supabase Auth. Lo único del hogar que
-- guarda la base son los perfiles de los niños (`hogar_perfiles`), de su cuenta.
--   · `enviar-codigo-hogar` (service role) pregunta a `hogar_codigo_nuevo` si puede salir un código (un minuto entre
--     envíos a un correo y 5 por hora, como en 0018) y si el correo ya tiene cuenta; si no la tiene, la crea sin
--     confirmar, y pide el código a Auth (`generateLink`, tipo `recovery`).
--   · La app confirma el código (`verifyOtp`), guarda el PIN (`updateUser`), entra (`signInWithPassword`) y sale
--     (`signOut` local) con Supabase Auth.
--
--   hogar_codigo_nuevo(correo)        → solo `enviar-codigo-hogar` (service_role): { ok, existe, tiene_pin }
--                                       | { ok: false, error: correo | espera }
--   hogar_perfiles()                  → con sesión: sus perfiles, también los eliminados (para quitarlos de cada dispositivo)
--   hogar_guardar_perfiles(perfiles)  → guarda los que traen un cambio más nuevo y devuelve hogar_perfiles
--   hogar_eliminar_cuenta()           → borra sus perfiles y, si la cuenta no es también de un educador o de Admin, la cuenta
--   cuenta_sin_confirmar(correo)      → solo `crear-cuenta-educador` (service_role): la cuenta que pidió un código en el
--                                       hogar y no lo confirmó, para que la invitación de un educador la termine
--
-- Una cuenta que pidió un código y no lo confirmó en un día se borra. No hay cuentas que conservar: la nube no existe
-- todavía y en local no había ninguna.

-- ═════════════════════════════════════════════════════════════════════════════
-- LO QUE SE VA: LA CUENTA, EL PIN, EL BLOQUEO Y LAS SESIONES PROPIAS
-- ═════════════════════════════════════════════════════════════════════════════
drop function hogar_codigo_nuevo(text);
drop function hogar_confirmar(text, text, text);
drop function hogar_entrar(text, text);
drop function hogar_cuenta(text);
drop function hogar_salir(text);
drop function hogar_eliminar_cuenta(text);
drop function hogar_perfiles(text);
drop function hogar_guardar_perfiles(text, jsonb);
drop function hogar_cuenta_de_sesion(text);
drop function hogar_abrir_sesion(bigint);
drop function hogar_falla(text);
drop table hogar_perfiles;
drop table hogar_sesiones;
drop table hogar_cuentas;

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS PERFILES, DE LA CUENTA DE AUTH
-- ═════════════════════════════════════════════════════════════════════════════
-- Los perfiles de los niños: lo mismo que guarda el dispositivo (apodo, avatar, mes y año, género) y lo que terminó y
-- dónde iba cada uno. `id` es el del dispositivo, al azar. Se van con la cuenta.
create table hogar_perfiles (
  usuario_id  uuid not null references auth.users (id) on delete cascade,
  id          text not null check (id ~ '^[A-Za-z0-9_-]{1,40}$'),
  nombre      text check (char_length(nombre) between 1 and 20),
  avatar      text check (avatar ~ '^[a-z]{1,20}$'),
  mes         smallint check (mes between 1 and 12),
  anio        smallint check (anio between 1990 and 2100),
  genero      text check (genero in ('nina', 'nino')),
  terminados  text[] not null default '{}' check (cardinality(terminados) <= 500),
  avance      jsonb check (avance is null or jsonb_typeof(avance) = 'object'),
  actualizado timestamptz not null,
  eliminado   boolean not null default false,
  creado      timestamptz not null default now(),
  primary key (usuario_id, id),
  check (eliminado or (nombre is not null and avatar is not null and mes is not null and anio is not null and genero is not null))
);

-- Cuántos códigos se le han mandado a cada correo: un minuto entre dos y 5 por hora, para que nadie use el envío para
-- llenar el buzón de otro. No bloquea ninguna cuenta: solo deja de salir correo.
create table codigos_de_correo (
  correo   text primary key,
  ultimo   timestamptz not null,
  desde    timestamptz not null,
  enviados int not null
);

-- Sin políticas: nadie las lee por la API; solo estas funciones.
alter table hogar_perfiles enable row level security;
alter table codigos_de_correo enable row level security;
revoke all on hogar_perfiles, codigos_de_correo from anon, authenticated;

-- ═════════════════════════════════════════════════════════════════════════════
-- QUÉ ES TENER CUENTA
-- ═════════════════════════════════════════════════════════════════════════════
-- Tiene cuenta quien confirmó su correo (con el código del hogar) o nació confirmado (una invitación). Quien pidió un
-- código en el hogar y no lo confirmó todavía no la tiene: no eligió su PIN.
create or replace function usuario_de_correo(p_correo text)
returns uuid
language sql stable security definer set search_path = public
as $$
  select id from auth.users
   where lower(email) = lower(btrim(coalesce(p_correo, ''))) and email_confirmed_at is not null
   order by created_at limit 1
$$;

-- Esa cuenta a medio crear, si la hay: la invitación de un educador la termina con su PIN en vez de crear otra.
create function cuenta_sin_confirmar(p_correo text)
returns uuid
language sql stable security definer set search_path = public
as $$
  select id from auth.users
   where lower(email) = lower(btrim(coalesce(p_correo, ''))) and email_confirmed_at is null
   order by created_at limit 1
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- EL CÓDIGO POR CORREO (solo la Edge Function)
-- ═════════════════════════════════════════════════════════════════════════════
-- Si puede salir un código para ese correo y lo anota; y si el correo ya tiene cuenta (`existe`: hay que crearla antes
-- de pedir el código a Auth; `tiene_pin`: el correo es el de un PIN nuevo y no el de crear la cuenta).
create function hogar_codigo_nuevo(p_correo text)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_correo text := lower(trim(coalesce(p_correo, '')));
  v_envios codigos_de_correo;
begin
  if char_length(v_correo) > 254 or v_correo !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('ok', false, 'error', 'correo');
  end if;

  -- Lo que quedó a medias hace más de un día: la cuenta del hogar que nunca confirmó su código y los conteos viejos.
  delete from auth.users
   where email_confirmed_at is null and raw_app_meta_data->>'origen' = 'hogar' and created_at < now() - interval '1 day';
  delete from codigos_de_correo where ultimo < now() - interval '1 day';

  insert into codigos_de_correo (correo, ultimo, desde, enviados)
  values (v_correo, '-infinity', now(), 0)
  on conflict (correo) do nothing;
  select * into v_envios from codigos_de_correo where correo = v_correo for update;

  if v_envios.ultimo > now() - interval '1 minute'
     or (v_envios.desde > now() - interval '1 hour' and v_envios.enviados >= 5) then
    return jsonb_build_object('ok', false, 'error', 'espera');
  end if;

  update codigos_de_correo
     set ultimo = now(),
         desde = case when desde > now() - interval '1 hour' then desde else now() end,
         enviados = case when desde > now() - interval '1 hour' then enviados + 1 else 1 end
   where correo = v_correo;

  return jsonb_build_object(
    'ok', true,
    'existe', exists (select 1 from auth.users where lower(email) = v_correo),
    'tiene_pin', usuario_de_correo(v_correo) is not null);
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- LA APP DEL HOGAR: LOS PERFILES Y ELIMINAR LA CUENTA (con la sesión de Auth)
-- ═════════════════════════════════════════════════════════════════════════════
-- Sin sesión, error 28000 (la app olvida la cuenta en ese dispositivo).
create function hogar_perfiles()
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  v_id uuid := auth.uid();
begin
  if v_id is null then
    raise exception 'Sin sesión' using errcode = '28000';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', id, 'nombre', nombre, 'avatar', avatar, 'mes', mes, 'anio', anio, 'genero', genero,
             'terminados', to_jsonb(terminados), 'avance', avance, 'actualizado', actualizado, 'eliminado', eliminado)
           order by creado, id)
      from hogar_perfiles where usuario_id = v_id), '[]'::jsonb);
end;
$$;

-- Hasta 20 perfiles por cuenta. La fecha de cada cambio la pone el dispositivo; si viene del futuro (un reloj mal
-- puesto), cuenta como ahora.
create function hogar_guardar_perfiles(p_perfiles jsonb)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_id          uuid := auth.uid();
  v_p           jsonb;
  v_actualizado timestamptz;
begin
  if v_id is null then
    raise exception 'Sin sesión' using errcode = '28000';
  end if;
  if jsonb_typeof(p_perfiles) is distinct from 'array' or jsonb_array_length(p_perfiles) > 50 then
    raise exception 'Los perfiles no son válidos' using errcode = '22023';
  end if;

  for v_p in select value from jsonb_array_elements(p_perfiles) loop
    v_actualizado := least(coalesce((v_p->>'actualizado')::timestamptz, now()), now());

    if coalesce((v_p->>'eliminado')::boolean, false) then
      insert into hogar_perfiles (usuario_id, id, actualizado, eliminado)
      values (v_id, v_p->>'id', v_actualizado, true)
      on conflict (usuario_id, id) do update
         set nombre = null, avatar = null, mes = null, anio = null, genero = null, terminados = '{}', avance = null,
             actualizado = excluded.actualizado, eliminado = true
       where hogar_perfiles.actualizado < excluded.actualizado;
    else
      insert into hogar_perfiles (usuario_id, id, nombre, avatar, mes, anio, genero, terminados, avance, actualizado)
      values (v_id, v_p->>'id', v_p->>'nombre', v_p->>'avatar', (v_p->>'mes')::smallint, (v_p->>'anio')::smallint,
              v_p->>'genero', array(select jsonb_array_elements_text(coalesce(v_p->'terminados', '[]'::jsonb))),
              nullif(v_p->'avance', 'null'::jsonb), v_actualizado)
      on conflict (usuario_id, id) do update
         set nombre = excluded.nombre, avatar = excluded.avatar, mes = excluded.mes, anio = excluded.anio,
             genero = excluded.genero, terminados = excluded.terminados, avance = excluded.avance,
             actualizado = excluded.actualizado, eliminado = false
       where hogar_perfiles.actualizado < excluded.actualizado;
    end if;
  end loop;

  if (select count(*) from hogar_perfiles where usuario_id = v_id and not eliminado) > 20 then
    raise exception 'Una cuenta tiene hasta 20 perfiles' using errcode = '22023';
  end if;
  return hogar_perfiles();
end;
$$;

-- Eliminar la cuenta desde la app del hogar: se van sus perfiles y, con ellos, la cuenta. Si esa cuenta es también de
-- un educador (aunque esté de baja: es su historial) o entra a Admin, la cuenta se queda: solo se borra lo del hogar.
-- Devuelve si la cuenta se borró.
create function hogar_eliminar_cuenta()
returns boolean
language plpgsql security definer set search_path = public
as $$
declare
  v_id uuid := auth.uid();
begin
  if v_id is null then
    raise exception 'Sin sesión' using errcode = '28000';
  end if;
  delete from hogar_perfiles where usuario_id = v_id;

  if exists (select 1 from educadores where usuario_id = v_id)
     or exists (select 1 from perfiles p
                 where p.usuario_id = v_id
                   and (p.superadmin
                        or exists (select 1 from organizacion_administradores a where a.perfil_id = p.id)
                        or exists (select 1 from organizacion_colaboradores c where c.perfil_id = p.id))) then
    return false;
  end if;
  delete from auth.users where id = v_id;
  return true;
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS CORREOS DEL CÓDIGO
-- ═════════════════════════════════════════════════════════════════════════════
-- El código ya no vence a los 15 minutos: dura lo que diga Supabase Auth (Email OTP Expiration).
update plantillas_correo
   set cuerpo = '{"es":"Hola:\n\nEscribe este código en la app para crear tu cuenta y elegir tu PIN:\n\n{codigo}\n\nSi no lo pediste, ignora este correo.","en":"Hello:\n\nEnter this code in the app to create your account and choose your PIN:\n\n{codigo}\n\nIf you did not ask for it, ignore this email."}'
 where clave = 'codigo_hogar';
update plantillas_correo
   set cuerpo = '{"es":"Hola:\n\nEscribe este código en la app para elegir un PIN nuevo:\n\n{codigo}\n\nTu PIN actual sigue valiendo hasta que elijas otro. Si no lo pediste, ignora este correo.","en":"Hello:\n\nEnter this code in the app to choose a new PIN:\n\n{codigo}\n\nYour current PIN keeps working until you choose another. If you did not ask for it, ignore this email."}'
 where clave = 'codigo_hogar_pin';

-- ═════════════════════════════════════════════════════════════════════════════
-- PERMISOS DE EJECUCIÓN
-- ═════════════════════════════════════════════════════════════════════════════
do $$
declare f text;
begin
  -- La app del hogar, con la sesión de la cuenta.
  foreach f in array array['hogar_perfiles()', 'hogar_guardar_perfiles(jsonb)', 'hogar_eliminar_cuenta()'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;

  -- Las Edge Functions, con la service role.
  foreach f in array array['hogar_codigo_nuevo(text)', 'cuenta_sin_confirmar(text)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end $$;
