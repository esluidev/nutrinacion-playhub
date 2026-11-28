-- La cuenta del adulto en la app del hogar (0020): una cuenta de Supabase Auth, su correo y su PIN. Confirmar el
-- código, elegir el PIN, entrar y salir son de Auth; aquí se prueba lo que es de la base: quién puede pedir un código
-- y cuándo, qué es tener cuenta, los perfiles de cada cuenta y eliminarla. No usa el seed: crea sus propios datos
-- (correos @hogar.test) en una transacción que se deshace.
--   ana (…01) y beto (…02): cuentas del hogar · edu (…03): también educadora · adm (…04): también entra a Admin
begin;
create extension if not exists pgtap with schema extensions;
select plan(52);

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

create function pruebas.como_service() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  execute 'set local role service_role';
end $$;

-- Un perfil como lo manda la app.
create function pruebas.perfil(p_id text, p_nombre text, p_actualizado timestamptz, p_eliminado boolean default false)
returns jsonb language sql as $$
  select jsonb_build_object('id', p_id, 'nombre', p_nombre, 'avatar', 'zorro', 'mes', 3, 'anio', 2018, 'genero', 'nino',
    'terminados', jsonb_build_array('GT-ALI-EL-HUEVO'), 'avance', jsonb_build_object('clave', 'GT-ALI-LA-LECHE', 'indice', 2, 'escenas', 6),
    'actualizado', p_actualizado, 'eliminado', p_eliminado)
$$;
grant execute on function pruebas.perfil(text, text, timestamptz, boolean) to authenticated;

-- El perfil con ese identificador en una lista (en la misma transacción, todos se crean a la vez).
create function pruebas.de(p_lista jsonb, p_id text) returns jsonb language sql as $$
  select p from jsonb_array_elements(p_lista) p where p->>'id' = p_id
$$;
grant execute on function pruebas.de(jsonb, text) to authenticated;

-- ── Datos propios ─────────────────────────────────────────────────────────────
insert into organizaciones (nombre, paises) values ('Hogar Org', '{GT}');
select set_config('t.org', (select id from organizaciones where nombre = 'Hogar Org')::text, true);

-- Cuentas ya confirmadas (con su PIN), como las deja Auth al confirmar el código o al aceptar una invitación.
insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', v.id, 'authenticated', 'authenticated', v.email, now(), v.app, '{}', now(), now()
  from (values
    ('90000000-0000-4000-8000-000000000001'::uuid, 'ana@hogar.test', '{"origen":"hogar"}'::jsonb),
    ('90000000-0000-4000-8000-000000000002'::uuid, 'beto@hogar.test', '{"origen":"hogar"}'::jsonb),
    ('90000000-0000-4000-8000-000000000003'::uuid, 'edu@hogar.test', '{}'::jsonb),
    ('90000000-0000-4000-8000-000000000004'::uuid, 'adm@hogar.test',
      jsonb_build_object('role', 'ADMIN', 'titular', true, 'organizacion_id', current_setting('t.org')::bigint))
  ) as v (id, email, app);
insert into educadores (nombre, correo, usuario_id, organizacion_id)
values ('Edu', 'edu@hogar.test', '90000000-0000-4000-8000-000000000003', current_setting('t.org')::bigint);

-- ── Nadie lee las tablas ni pide un código por la API ─────────────────────────
select pruebas.como_anon();
select throws_ok('select * from hogar_perfiles', '42501', null, 'anon no lee los perfiles');
select throws_ok('select * from codigos_de_correo', '42501', null, 'ni a quién se le mandaron códigos');
select throws_ok($$select hogar_codigo_nuevo('ana@hogar.test')$$, '42501', null, 'ni pide un código: solo la Edge Function');
select throws_ok($$select hogar_perfiles()$$, '42501', null, 'y sin sesión no hay perfiles');
select throws_ok($$select hogar_eliminar_cuenta()$$, '42501', null, 'ni cuenta que eliminar');
select pruebas.como('90000000-0000-4000-8000-000000000001');
select throws_ok('select * from hogar_perfiles', '42501', null, 'con cuenta tampoco se lee la tabla: todo va por las funciones');
select throws_ok($$select hogar_codigo_nuevo('beto@hogar.test')$$, '42501', null, 'ni se pide un código para otro');
select throws_ok($$select cuenta_sin_confirmar('beto@hogar.test')$$, '42501', null, 'ni se pregunta por las cuentas a medio crear');

-- ── El código: cuándo puede salir y para quién ────────────────────────────────
select pruebas.como_service();
select is(hogar_codigo_nuevo(' Nueva@Hogar.TEST '), '{"ok": true, "existe": false, "tiene_pin": false}'::jsonb,
  'un correo nuevo: puede salir, y la Edge Function crea la cuenta antes de pedir el código');
select is(hogar_codigo_nuevo('nueva@hogar.test')->>'error', 'espera', 'otro antes de un minuto, no');
select is(hogar_codigo_nuevo('no-es-correo')->>'error', 'correo', 'un correo mal escrito, tampoco');
select is(hogar_codigo_nuevo('ana@hogar.test'), '{"ok": true, "existe": true, "tiene_pin": true}'::jsonb,
  'quien ya tiene cuenta: el correo es el de un PIN nuevo');
reset role;
select is((select correo from codigos_de_correo where correo = 'nueva@hogar.test'), 'nueva@hogar.test', 'el correo se cuenta en minúsculas y sin espacios');
update codigos_de_correo set ultimo = now() - interval '2 minutes', enviados = 5 where correo = 'ana@hogar.test';
select pruebas.como_service();
select is(hogar_codigo_nuevo('ana@hogar.test')->>'error', 'espera', 'y no salen más de 5 por hora a un correo');
reset role;
update codigos_de_correo set desde = now() - interval '61 minutes' where correo = 'ana@hogar.test';
select pruebas.como_service();
select is(hogar_codigo_nuevo('ana@hogar.test')->>'ok', 'true', 'pasada la hora, vuelve a salir');
select pruebas.como('90000000-0000-4000-8000-000000000001');
select is(jsonb_array_length(hogar_perfiles()), 0, 'que le pidan códigos no le bloquea la cuenta: Ana sigue entrando');

-- ── Qué es tener cuenta: quien pidió un código y no lo confirmó todavía no la tiene ──
reset role;
insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values ('00000000-0000-0000-0000-000000000000', '90000000-0000-4000-8000-000000000010', 'authenticated', 'authenticated',
        'nueva@hogar.test', null, '{"origen":"hogar"}', '{}', now(), now());
select is(usuario_de_correo('nueva@hogar.test'), null, 'pidió el código y no lo confirmó: todavía no tiene cuenta');
select is(usuario_de_correo('ANA@hogar.test'), '90000000-0000-4000-8000-000000000001'::uuid, 'Ana, que lo confirmó, sí');
update codigos_de_correo set ultimo = now() - interval '2 minutes' where correo = 'nueva@hogar.test';
select pruebas.como_service();
select is(hogar_codigo_nuevo('nueva@hogar.test'), '{"ok": true, "existe": true, "tiene_pin": false}'::jsonb,
  'si pide otro código, la cuenta a medio crear ya existe y el correo sigue siendo el de crearla');
select is(cuenta_sin_confirmar('Nueva@hogar.test'), '90000000-0000-4000-8000-000000000010'::uuid,
  'la invitación de un educador a ese correo encuentra la cuenta a medio crear, para terminarla');
select is(cuenta_sin_confirmar('ana@hogar.test'), null, 'y no confunde con ella una cuenta confirmada');
-- A ese correo lo invitan como educador: la página del enlace le pide elegir su PIN, no entrar.
reset role;
insert into educadores (nombre, correo, acceso_token, acceso_expira_en, organizacion_id)
values ('Nueva', 'nueva@hogar.test', 'enlace-de-nueva', now() + interval '7 days', current_setting('t.org')::bigint);
select pruebas.como_anon();
select is(educador_acceso('enlace-de-nueva')->>'tiene_cuenta', 'false', 'para la invitación de un educador, una cuenta sin confirmar no es tener cuenta');

-- ── Lo que quedó a medias hace más de un día se borra ─────────────────────────
reset role;
insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '90000000-0000-4000-8000-000000000011', 'authenticated', 'authenticated',
   'vieja@hogar.test', null, '{"origen":"hogar"}', '{}', now() - interval '2 days', now()),
  ('00000000-0000-0000-0000-000000000000', '90000000-0000-4000-8000-000000000012', 'authenticated', 'authenticated',
   'otra-vieja@hogar.test', null, '{}', '{}', now() - interval '2 days', now());
update auth.users set created_at = now() - interval '2 days' where id = '90000000-0000-4000-8000-000000000002';
select pruebas.como_service();
select is(hogar_codigo_nuevo('alguien@hogar.test')->>'ok', 'true', 'al pedir un código cualquiera…');
reset role;
select is((select count(*)::int from auth.users where email = 'vieja@hogar.test'), 0, '…se borra la cuenta del hogar que no confirmó su código en un día');
select is((select count(*)::int from auth.users where email = 'otra-vieja@hogar.test'), 1, 'pero no una sin confirmar que no nació en el hogar');
select is((select count(*)::int from auth.users where email = 'beto@hogar.test'), 1, 'ni una confirmada, por vieja que sea');
select is((select count(*)::int from auth.users where email = 'nueva@hogar.test'), 1, 'ni la que pidió su código hoy');

-- ── Los perfiles: al crear la cuenta suben los del dispositivo ────────────────
select pruebas.como('90000000-0000-4000-8000-000000000001');
select is(jsonb_array_length(hogar_perfiles()), 0, 'una cuenta nueva no tiene perfiles');
select set_config('t.r', hogar_guardar_perfiles(jsonb_build_array(
  pruebas.perfil('p-leo', 'Leo', now() - interval '1 hour'), pruebas.perfil('p-ana', 'Ana', now() - interval '1 hour')))::text, true);
select is(jsonb_array_length(current_setting('t.r')::jsonb), 2, 'suben los perfiles del dispositivo');
select is(pruebas.de(current_setting('t.r')::jsonb, 'p-leo')->'terminados'->>0, 'GT-ALI-EL-HUEVO', 'con lo que terminó');
select is(pruebas.de(current_setting('t.r')::jsonb, 'p-leo')->'avance'->>'indice', '2', 'y dónde iba');
select is(pruebas.de(hogar_guardar_perfiles(jsonb_build_array(pruebas.perfil('p-leo', 'Leíto', now() - interval '2 hours'))), 'p-leo')->>'nombre',
  'Leo', 'un cambio más viejo que el guardado no lo pisa');
select is(pruebas.de(hogar_guardar_perfiles(jsonb_build_array(pruebas.perfil('p-leo', 'Leíto', now()))), 'p-leo')->>'nombre',
  'Leíto', 'uno más nuevo, sí');
select is(pruebas.de(hogar_guardar_perfiles(jsonb_build_array(pruebas.perfil('p-reloj', 'Reloj', now() + interval '1 day'))), 'p-reloj')->>'actualizado',
  to_jsonb(now()) #>> '{}', 'una fecha del futuro (un reloj mal puesto) cuenta como ahora');
select set_config('t.r', hogar_guardar_perfiles(jsonb_build_array(
  jsonb_build_object('id', 'p-ana', 'actualizado', now(), 'eliminado', true)))::text, true);
select is(pruebas.de(current_setting('t.r')::jsonb, 'p-ana')->>'eliminado', 'true',
  'uno eliminado queda marcado, para quitarlo de los demás dispositivos');
select is(pruebas.de(current_setting('t.r')::jsonb, 'p-ana')->>'nombre', null, 'y sin sus datos');
select throws_ok($$select hogar_guardar_perfiles((select jsonb_agg(pruebas.perfil('p-' || i, 'N' || i, now())) from generate_series(1, 21) i))$$,
  '22023', null, 'hasta 20 perfiles por cuenta');
select throws_ok($$select hogar_guardar_perfiles(jsonb_build_array(pruebas.perfil('p-x', 'X', now()) || '{"genero":"otro"}'))$$,
  '23514', null, 'el género, solo niña o niño');

-- ── Otra cuenta no ve los de Ana ──────────────────────────────────────────────
select pruebas.como('90000000-0000-4000-8000-000000000002');
select is(jsonb_array_length(hogar_perfiles()), 0, 'otra cuenta no ve los perfiles de Ana');
select is(pruebas.de(hogar_guardar_perfiles(jsonb_build_array(pruebas.perfil('p-leo', 'Otro', now()))), 'p-leo')->>'nombre',
  'Otro', 'y el mismo identificador en otra cuenta es otro perfil');
select pruebas.como('90000000-0000-4000-8000-000000000001');
select is(pruebas.de(hogar_perfiles(), 'p-leo')->>'nombre', 'Leíto', 'sin tocar el de Ana');

-- ── Eliminar la cuenta ────────────────────────────────────────────────────────
select pruebas.como('90000000-0000-4000-8000-000000000002');
select is(hogar_eliminar_cuenta(), true, 'una cuenta que es solo del hogar se borra entera');
reset role;
select is((select count(*)::int from auth.users where id = '90000000-0000-4000-8000-000000000002'), 0, 'ya no existe');
select is((select count(*)::int from hogar_perfiles where usuario_id = '90000000-0000-4000-8000-000000000002'), 0, 'ni sus perfiles');
select is((select count(*)::int from hogar_perfiles where usuario_id = '90000000-0000-4000-8000-000000000001' and not eliminado), 2, 'los de Ana siguen ahí');

-- La misma cuenta es de una educadora: en el hogar guarda perfiles, y al eliminar se va solo lo del hogar.
select pruebas.como('90000000-0000-4000-8000-000000000003');
select is(jsonb_array_length(hogar_guardar_perfiles(jsonb_build_array(pruebas.perfil('p-hija', 'Hija', now())))), 1,
  'una educadora usa su misma cuenta en la app del hogar');
select is(hogar_eliminar_cuenta(), false, 'al eliminarla desde el hogar, la cuenta se queda: es también de una educadora');
select is(jsonb_array_length(hogar_perfiles()), 0, 'pero sus perfiles del hogar se borran');
select is(educador_sesion()->>'correo', 'edu@hogar.test', 'y sigue entrando a Educators');
reset role;
-- La baja la da la base, sin la sesión de la educadora (con sesión, solo un administrador de su organización).
select set_config('request.jwt.claims', '', true);
update educadores set deleted_at = now() where correo = 'edu@hogar.test';
select pruebas.como('90000000-0000-4000-8000-000000000003');
select is(hogar_eliminar_cuenta(), false, 'también si la organización la dio de baja: la cuenta guarda su historial');

select pruebas.como('90000000-0000-4000-8000-000000000004');
select is(hogar_eliminar_cuenta(), false, 'y quien entra a Admin tampoco pierde su cuenta desde el hogar');
reset role;
select is((select count(*)::int from auth.users where id in ('90000000-0000-4000-8000-000000000003', '90000000-0000-4000-8000-000000000004')), 2,
  'las dos cuentas siguen existiendo');

select * from finish();
rollback;
