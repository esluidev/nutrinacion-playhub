-- «Olvidé mi clave» (0021), igual en Admin, Educators y la app del hogar: a qué correo le sale un enlace y cuándo.
-- Usar el enlace y guardar la clave nueva son de Supabase Auth; aquí se prueba lo que decide la base. No usa el
-- seed: crea sus propios datos (correos @rec.test) en una transacción que se deshace.
--   adm (…01) administra una organización · edu (…02) es educadora · fam (…03) es una familia · med (…04) dejó su
--   cuenta del hogar a medio crear
begin;
create extension if not exists pgtap with schema extensions;
select plan(22);

create schema pruebas;
grant usage on schema pruebas to anon, authenticated, service_role;

create function pruebas.como(p_usuario uuid) returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', p_usuario, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

create function pruebas.como_anon() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  execute 'set local role anon';
end $$;

create function pruebas.como_servicio() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  execute 'set local role service_role';
end $$;

-- ── Datos propios ─────────────────────────────────────────────────────────────
insert into organizaciones (nombre, paises) values ('Rec Org', '{GT}');
select set_config('t.org', (select id from organizaciones where nombre = 'Rec Org')::text, true);

insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', v.id, 'authenticated', 'authenticated', v.email, v.confirmado, v.app, '{}', now(), now()
  from (values
    ('50000000-0000-4000-8000-000000000001'::uuid, 'adm@rec.test', now(),
      jsonb_build_object('role', 'ADMIN', 'titular', true, 'organizacion_id', current_setting('t.org')::bigint)),
    ('50000000-0000-4000-8000-000000000002'::uuid, 'edu@rec.test', now(), '{}'::jsonb),
    ('50000000-0000-4000-8000-000000000003'::uuid, 'fam@rec.test', now(), '{"origen":"hogar"}'::jsonb),
    ('50000000-0000-4000-8000-000000000004'::uuid, 'med@rec.test', null::timestamptz, '{"origen":"hogar"}'::jsonb)
  ) as v (id, email, confirmado, app);
insert into educadores (nombre, correo, usuario_id, organizacion_id)
values ('Edu', 'edu@rec.test', '50000000-0000-4000-8000-000000000002', current_setting('t.org')::bigint);

-- ── El enlace del titular ya no existe ────────────────────────────────────────
select hasnt_function('public', 'recuperacion_autorizar', array['text'], 'nadie genera ya un enlace de recuperación para otro: ni el titular ni soporte');
select hasnt_function('public', 'educador_cuenta_para_codigo', array['text'], 'y recuperar la clave ya no es solo para educadores');

-- ── Pedir el enlace es solo de la Edge Function ───────────────────────────────
select pruebas.como_anon();
select throws_ok($$ select clave_enlace_nuevo('adm@rec.test') $$, '42501', null, 'anon no pregunta por un correo: solo la Edge Function');
select throws_ok($$ select enlace_puede_salir('adm@rec.test') $$, '42501', null, 'ni cuenta envíos');
select pruebas.como('50000000-0000-4000-8000-000000000001');
select throws_ok($$ select clave_enlace_nuevo('edu@rec.test') $$, '42501', null, 'con cuenta tampoco: ni el titular averigua quién tiene cuenta');

-- ── A quién le sale: a cualquier cuenta, sea de Admin, de un educador o de una familia ──
select pruebas.como_servicio();
select is(clave_enlace_nuevo('adm@rec.test'), '{"existe": true, "espera": false}'::jsonb, 'a quien administra una organización');
select is(clave_enlace_nuevo(' EDU@Rec.Test '), '{"existe": true, "espera": false}'::jsonb, 'a una educadora (el correo no distingue mayúsculas ni espacios)');
select is(clave_enlace_nuevo('fam@rec.test'), '{"existe": true, "espera": false}'::jsonb, 'y a una familia: es la misma clave en las tres apps');
select is(clave_enlace_nuevo('nadie@rec.test'), '{"existe": false, "espera": false}'::jsonb, 'a un correo sin cuenta no se le manda nada');
select is(clave_enlace_nuevo('med@rec.test'), '{"existe": false, "espera": false}'::jsonb,
  'ni a quien dejó su cuenta del hogar a medio crear: su enlace es el de crearla');
reset role;
select is((select count(*)::int from enlaces_de_correo where correo in ('nadie@rec.test', 'med@rec.test')), 0,
  'y a esos correos no se les cuenta ningún envío');

-- ── Cuándo: un minuto entre dos y 5 por hora, sin bloquear la cuenta ──────────
select pruebas.como_servicio();
select is(clave_enlace_nuevo('adm@rec.test'), '{"existe": true, "espera": true}'::jsonb, 'otro antes de un minuto no sale');
reset role;
update enlaces_de_correo set ultimo = now() - interval '2 minutes' where correo = 'adm@rec.test';
select pruebas.como_servicio();
select is(clave_enlace_nuevo('adm@rec.test')->>'espera', 'false', 'pasado el minuto, sí');
reset role;
update enlaces_de_correo set ultimo = now() - interval '2 minutes', enviados = 5 where correo = 'adm@rec.test';
select pruebas.como_servicio();
select is(clave_enlace_nuevo('adm@rec.test')->>'espera', 'true', 'pero no más de 5 por hora a un correo');
reset role;
update enlaces_de_correo set desde = now() - interval '61 minutes' where correo = 'adm@rec.test';
select pruebas.como_servicio();
select is(clave_enlace_nuevo('adm@rec.test')->>'espera', 'false', 'pasada la hora, vuelve a salir');
reset role;
select is((select enviados from enlaces_de_correo where correo = 'adm@rec.test'), 1, 'y la cuenta de envíos empieza otra vez');

-- ── El mismo conteo para el enlace de la cuenta del hogar ─────────────────────
select pruebas.como_servicio();
select is(hogar_enlace_nuevo('fam@rec.test')->>'error', 'espera', 'quien acaba de pedir uno para su clave no recibe otro desde el hogar');
select is(hogar_enlace_nuevo('med@rec.test'), '{"ok": true, "existe": true, "tiene_pin": false}'::jsonb,
  'la cuenta a medio crear sí recibe el suyo, el de crearla');
select is(hogar_enlace_nuevo('med@rec.test')->>'error', 'espera', 'y otro antes de un minuto, no');
select is(hogar_enlace_nuevo('no-es-correo')->>'error', 'correo', 'un correo mal escrito no cuenta');

-- ── Que le pidan enlaces no le cierra la cuenta a nadie ───────────────────────
select pruebas.como('50000000-0000-4000-8000-000000000002');
select is(educador_sesion()->>'correo', 'edu@rec.test', 'la educadora sigue entrando con su clave de siempre');
select pruebas.como('50000000-0000-4000-8000-000000000003');
select is(jsonb_array_length(hogar_perfiles()), 0, 'y la familia también');

select * from finish();
rollback;
