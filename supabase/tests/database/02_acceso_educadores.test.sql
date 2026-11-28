-- El educador con su cuenta de Supabase Auth y por invitación (0019). Las funciones `educador_*` saben quién es por la
-- sesión: aquí cada bloque actúa como una cuenta (`pruebas.como`), como anon o como la service role de las Edge
-- Functions. No usa el seed: crea sus propios datos (prefijo «Acceso», correos @acc.test) en una transacción que se
-- deshace.
--   maria@acc.test (…11, Acceso Centro) · pedro@acc.test (…12, Acceso Norte): ya aceptaron
--   lucia@acc.test con su invitación pendiente, sin cuenta todavía (Acceso Centro)
--   otra@acc.test (…14): una cuenta ajena, la de quien intenta colarse
begin;
create extension if not exists pgtap with schema extensions;
select plan(90);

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

-- Las Edge Functions (`crear-cuenta-educador`, `enviar-codigo-pin`) llaman con la service role.
create function pruebas.como_servicio() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  execute 'set local role service_role';
end $$;

-- ── Datos propios ─────────────────────────────────────────────────────────────
insert into organizaciones (nombre, paises) values ('Acceso Centro', '{GT}'), ('Acceso Norte', '{GT}');
insert into organizacion_licencias (organizacion_id, fecha_inicio) select id, current_date - 30 from organizaciones where nombre like 'Acceso %';
select set_config('t.centro', (select id from organizaciones where nombre = 'Acceso Centro')::text, true);
select set_config('t.norte', (select id from organizaciones where nombre = 'Acceso Norte')::text, true);

-- …02 admin de Centro · …03 colaborador de Centro · …04 admin de Norte · …11 María · …12 Pedro · …14 una cuenta ajena
-- Con el correo confirmado, como nacen las cuentas de una invitación: quien pidió un código en el hogar y no lo
-- confirmó todavía no tiene cuenta (0020, `09_cuenta_del_hogar.test.sql`).
insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', v.id, 'authenticated', 'authenticated', v.email, now(), v.app, '{}', now(), now()
  from (values
    ('30000000-0000-4000-8000-000000000002'::uuid, 'a@acc.test',
      jsonb_build_object('role', 'ADMIN', 'titular', true, 'organizacion_id', current_setting('t.centro')::bigint)),
    ('30000000-0000-4000-8000-000000000003'::uuid, 'c@acc.test',
      jsonb_build_object('role', 'COLABORADOR', 'organizacion_id', current_setting('t.centro')::bigint)),
    ('30000000-0000-4000-8000-000000000004'::uuid, 'n@acc.test',
      jsonb_build_object('role', 'ADMIN', 'titular', true, 'organizacion_id', current_setting('t.norte')::bigint)),
    ('30000000-0000-4000-8000-000000000011'::uuid, 'maria@acc.test', '{}'::jsonb),
    ('30000000-0000-4000-8000-000000000012'::uuid, 'pedro@acc.test', '{}'::jsonb),
    ('30000000-0000-4000-8000-000000000014'::uuid, 'otra@acc.test', '{}'::jsonb)
  ) as v (id, email, app);

insert into storyboards (clave, slug, titulo, categoria, subcategoria, edicion, idiomas, duracion_min, numero_escenas, estado_publicacion, paises_disponibles)
values ('b0000000-0000-4000-8000-000000000001', 'acc-huevo', '{"es":"El huevo"}', 'ALIMENTACION', 'NUTRIENTES', 'KIDS', '{es}', 30, 4, 'PUBLICADO', '{GT}');
select set_config('t.sb', (select id from storyboards where slug = 'acc-huevo')::text, true);
insert into guia_escenas (guia_id, orden, carpeta, titulo, verbo)
select g.id, e.orden, e.carpeta, jsonb_build_object('es', e.carpeta), jsonb_build_object('es', e.verbo)
  from guias g, (values (1, 'bienvenida', 'Situar'), (2, 'origen', 'Reconocer'), (3, 'descubrimiento', 'Descubrir'), (4, 'preparacion', 'Secuenciar')) e(orden, carpeta, verbo)
 where g.storyboard_id = current_setting('t.sb')::bigint;

insert into educadores (nombre, apellido, correo, usuario_id, acceso_token, acceso_expira_en, organizacion_id) values
  ('María', 'López', 'maria@acc.test', '30000000-0000-4000-8000-000000000011', null, null, current_setting('t.centro')::bigint),
  ('Lucía', 'Gómez', 'Lucia@acc.test', null, 'enlace-de-lucia', now() + interval '7 days', current_setting('t.centro')::bigint),
  ('Pedro', 'Ramírez', 'pedro@acc.test', '30000000-0000-4000-8000-000000000012', null, null, current_setting('t.norte')::bigint);
select set_config('t.lucia', (select id from educadores where correo = 'Lucia@acc.test')::text, true);
select set_config('t.maria', (select id from educadores where correo = 'maria@acc.test')::text, true);
select set_config('t.pedro', (select id from educadores where correo = 'pedro@acc.test')::text, true);

-- Lugares y grupos de audiencia (tarea 021).
insert into lugares (nombre, organizacion_id) values
  ('Acceso Sede central', current_setting('t.centro')::bigint), ('Acceso Sede Norte', current_setting('t.norte')::bigint);
insert into grupos_audiencia (nombre, organizacion_id) values
  ('Acceso 2.º B', current_setting('t.centro')::bigint), ('Acceso 3.º A', current_setting('t.norte')::bigint);

insert into jornadas (nombre, lugar_id, fecha_inicio, fecha_fin, organizacion_id)
values ('Acceso Jornada', (select id from lugares where nombre = 'Acceso Sede central'), current_date - 3, current_date + 16,
        current_setting('t.centro')::bigint);
select set_config('t.jornada', (select id from jornadas where nombre = 'Acceso Jornada')::text, true);

-- Un workshop publicado (devuelve su id); con feedback, queda finalizado.
create function pruebas.workshop(p_dias int, p_org bigint, p_educador bigint, p_jornada bigint default null, p_feedback boolean default false)
returns bigint language plpgsql as $$
declare v_w bigint; v_a bigint;
begin
  insert into workshops (fecha, hora_inicio, hora_fin, espacio, idioma_contenido, storyboard_id, organizacion_id, jornada_id,
                         lugar_id, grupo_audiencia_id)
  values (current_date + p_dias, '09:00', '09:30', 'Aula', 'es', current_setting('t.sb')::bigint, p_org, p_jornada,
          (select id from lugares where organizacion_id = p_org), (select id from grupos_audiencia where organizacion_id = p_org and not abierto))
  returning id into v_w;
  insert into workshop_educadores (workshop_id, educador_id) values (v_w, p_educador) returning id into v_a;
  update workshops set estado = 'PUBLICADO' where id = v_w;
  if p_feedback then
    update workshop_educadores set iniciado_en = now() - interval '1 day', estado = 'EN_CURSO' where id = v_a;
    insert into workshop_feedback (workshop_educador_id, calificacion, asistentes_reales, asistentes_ninas, asistentes_ninos,
                                   participacion_grupo, claridad_contenido)
    values (v_a, 5, 20, 11, 9, 'ALTA', 'CLARA');
  end if;
  return v_w;
end $$;

-- María: dos ya dados con su feedback, uno pasado sin cerrar, dos hoy, uno por venir, uno
-- cancelado y un borrador (que no ve). Pedro: uno hoy en Norte.
select pruebas.workshop(-8, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint, null, true);
select pruebas.workshop(-3, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint, current_setting('t.jornada')::bigint, true);
select set_config('t.ayer', pruebas.workshop(-1, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint)::text, true);
update workshops set estado = 'FINALIZADO' where id = current_setting('t.ayer')::bigint;
select set_config('t.hoy', pruebas.workshop(0, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint, current_setting('t.jornada')::bigint)::text, true);
select pruebas.workshop(0, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint, current_setting('t.jornada')::bigint);
select pruebas.workshop(4, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint, current_setting('t.jornada')::bigint);
select set_config('t.cancelado', pruebas.workshop(5, current_setting('t.centro')::bigint, current_setting('t.maria')::bigint)::text, true);
update workshops set estado = 'CANCELADO', motivo_cancelacion = 'Feriado escolar' where id = current_setting('t.cancelado')::bigint;
insert into workshops (fecha, idioma_contenido, storyboard_id, organizacion_id)
values (current_date + 20, 'es', current_setting('t.sb')::bigint, current_setting('t.centro')::bigint);
select set_config('t.taller_pedro', pruebas.workshop(0, current_setting('t.norte')::bigint, current_setting('t.pedro')::bigint)::text, true);
-- El título que escribió la organización (0016); los demás no tienen.
update workshops set titulo = 'El huevo en el desayuno' where id = current_setting('t.hoy')::bigint;

-- ── Sin sesión, o con una cuenta que no es de un educador ─────────────────────
select pruebas.como_anon();
select throws_ok($$ select educador_sesion() $$, '42501', null, 'sin sesión no hay ficha');
select throws_ok($$ select educador_workshops() $$, '42501', null, 'ni workshops');
select pruebas.como('30000000-0000-4000-8000-000000000002');
select throws_ok($$ select educador_sesion() $$, '28000', null,
  'una cuenta que solo entra a Admin no es de un educador: Educators la devuelve a «Entrar»');
select throws_ok($$ select educador_workshops() $$, '28000', null, 'y no ve workshops');

-- ── La invitación de Lucía, que todavía no tiene cuenta ───────────────────────
select pruebas.como_anon();
select is(educador_acceso('enlace-de-lucia')->>'correo', 'lucia@acc.test', 'el enlace dice de quién es, con el correo en minúsculas');
select is(educador_acceso('enlace-de-lucia')->>'organizacion', 'Acceso Centro', 'y quién la invita');
select is(educador_acceso('enlace-de-lucia')->>'tiene_cuenta', 'false', 'y que ese correo todavía no tiene cuenta: elegirá su PIN');
select is(educador_acceso('enlace-falso')->>'error', 'no_vale', 'un enlace falso no vale');
select throws_ok($$ select educador_aceptar_acceso('enlace-de-lucia') $$, '42501', null, 'sin sesión no se acepta: la cuenta la crea la Edge Function');
select throws_ok($$ select educador_vincular_acceso('enlace-de-lucia', '30000000-0000-4000-8000-000000000014') $$, '42501', null,
  'y vincular una cuenta es solo de la service role');
select pruebas.como('30000000-0000-4000-8000-000000000014');
select is(educador_aceptar_acceso('enlace-de-lucia')->>'error', 'otro_correo', 'otra cuenta no acepta la invitación de Lucía');
select throws_ok($$ select educador_vincular_acceso('enlace-de-lucia', '30000000-0000-4000-8000-000000000014') $$, '42501', null,
  'ni puede vincularse por su cuenta');

-- `crear-cuenta-educador`: crea la cuenta de Lucía (aquí, a mano) y la deja en la organización.
reset role;
insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values ('00000000-0000-0000-0000-000000000000', '30000000-0000-4000-8000-000000000013', 'authenticated', 'authenticated',
        'lucia@acc.test', now(), '{}', '{}', now(), now());
select pruebas.como_servicio();
select is(educador_vincular_acceso('enlace-de-lucia', '30000000-0000-4000-8000-000000000014')->>'error', 'otro_correo',
  'la service role tampoco vincula la invitación a la cuenta de otro correo');
select is(educador_vincular_acceso('enlace-de-lucia', '30000000-0000-4000-8000-000000000013')->>'ok', 'true',
  'con su cuenta recién creada, queda en la organización');
select is(educador_vincular_acceso('enlace-de-lucia', '30000000-0000-4000-8000-000000000013')->>'error', 'no_vale', 'el enlace vale una vez');
select pruebas.como_anon();
select is(educador_acceso('enlace-de-lucia')->>'error', 'no_vale', 'y ya no dice nada');
select pruebas.como('30000000-0000-4000-8000-000000000013');
select is(educador_sesion()->>'correo', 'lucia@acc.test', 'Lucía entra con su cuenta y la ficha dice quién es');

-- ── María: su sesión ──────────────────────────────────────────────────────────
select pruebas.como('30000000-0000-4000-8000-000000000011');
select is(educador_sesion()->>'correo', 'maria@acc.test', 'la sesión dice quién es');
select is(
  (select array_agg(o->>'nombre') from jsonb_array_elements(educador_sesion()->'organizaciones') o),
  array['Acceso Centro'], 'y en qué organizaciones trabaja');
select is(educador_sesion()->'organizaciones'->0 ? 'comunidades', false,
  'la organización va sola, sin comunidades');

-- ── Sus workshops y su guía ───────────────────────────────────────────────────
select is(jsonb_array_length(educador_workshops()), 7,
  've 7 workshops: publicados, finalizados y el cancelado (no el borrador ni los de otros)');
select is(
  (select array_agg(distinct t->'organizacion'->>'nombre') from jsonb_array_elements(educador_workshops()) t),
  array['Acceso Centro'], 'cada workshop dice de qué organización es');
select is(
  (select count(*)::int from jsonb_array_elements(educador_workshops()) t where t->'jornada' <> 'null'),
  4, 'y de qué jornada, si es parte de una');
select is(
  (select t->'jornada'->>'nombre' || ' ' || (t->'jornada'->>'fecha_inicio') from jsonb_array_elements(educador_workshops()) t
    where t->>'id' = current_setting('t.hoy')),
  'Acceso Jornada ' || (current_date - 3)::text, 'con su nombre y sus fechas');
select is(
  (select t->>'titulo' from jsonb_array_elements(educador_workshops()) t
    where t->>'id' = current_setting('t.hoy')),
  'El huevo en el desayuno', 'trae el título que le puso la organización');
select is(
  (select t->'storyboard'->>'clave' from jsonb_array_elements(educador_workshops()) t
    where t->>'id' = current_setting('t.hoy')),
  'b0000000-0000-4000-8000-000000000001', 'y la clave de su storyboard, con la que se abre el runner');
select is(
  (select concat_ws(' | ', t->'jornada'->>'ubicacion', t->>'lugar', t->>'grupo', t->>'grupoAbierto')
     from jsonb_array_elements(educador_workshops()) t where t->>'id' = current_setting('t.hoy')),
  'Acceso Sede central | Aula | Acceso 2.º B | false', 'dentro de una jornada: el lugar de la jornada, el espacio del taller y el grupo (tarea 021)');
select is(
  (select t->>'lugar' from jsonb_array_elements(educador_workshops()) t
    where t->>'id' = current_setting('t.ayer')),
  'Acceso Sede central · Aula', 'suelto: el lugar y su espacio');
select is(
  (select count(*)::int from jsonb_array_elements(educador_workshops()) t where t->'titulo' = 'null'),
  6, 'y null si no tiene: Educators usa el del storyboard');
select is(
  (select count(*)::int from jsonb_array_elements(educador_workshops()) t where t->'cierre' <> 'null'),
  2, 'dos ya tienen su feedback');
select is(
  (select t->>'motivoCancelacion' from jsonb_array_elements(educador_workshops()) t
    where t->>'estadoWorkshop' = 'cancelado'),
  'Feriado escolar', 'el cancelado llega con su motivo');
select is(
  (select t->'storyboard'->>'eje' from jsonb_array_elements(educador_workshops()) t limit 1),
  'alimentacion', 'cada workshop trae la carpeta de la categoría para la URL del runner');
select is(jsonb_array_length(educador_workshops(current_date, current_date)), 2,
  'filtra por rango de fechas');

select is((select count(*)::int from jsonb_object_keys(educador_guia(current_setting('t.hoy')::bigint))), 4,
  'la guía trae sus 4 escenas');
select is(educador_guia(current_setting('t.hoy')::bigint)->'bienvenida'->>'verb', 'Situar',
  'con las claves del contrato del runner');
select is(educador_guia(current_setting('t.hoy')::bigint)->'descubrimiento'->>'order', '3',
  'y el orden de cada escena, para mostrarla en la ficha (0015)');
select is(educador_guia(current_setting('t.hoy')::bigint)->'origen'->>'title', 'origen',
  'y su título en el idioma del taller');
select throws_ok(
  format('select educador_guia(%s)', current_setting('t.taller_pedro')),
  '42501', null, 'no puede leer la guía de un workshop que no es suyo');
select throws_ok(
  format('select educador_iniciar(%s)', current_setting('t.cancelado')),
  '42501', null, 'no puede empezar un workshop cancelado');

-- ── Ejecución y feedback ──────────────────────────────────────────────────────
select lives_ok(format('select educador_iniciar(%s)', current_setting('t.hoy')),
  'el runner dijo «listo»: empieza');
select is((select count(*)::int from workshop_educadores), 0, 'la cuenta de un educador no lee asignaciones directamente: todo va por las funciones');
reset role;
select is((select estado::text from workshop_educadores we where we.workshop_id = current_setting('t.hoy')::bigint
              and we.educador_id = current_setting('t.maria')::bigint), 'EN_CURSO', 'la asignación queda en curso');
select pruebas.como('30000000-0000-4000-8000-000000000011');
select is(
  educador_guardar_feedback(current_setting('t.hoy')::bigint,
    '{"calificacion": 4, "asistentes": 22, "ninas": 12, "participacion": "alta", "claridad": "clara", "costo": "", "faltoMaterial": "Láminas"}'),
  '{"calificacion": 4, "asistentes": 22, "ninas": 12, "ninos": 10, "participacion": "alta", "claridad": "clara", "costo": "", "faltoMaterial": "Láminas", "dispositivos": null}'::jsonb,
  'guarda el feedback del grupo; con las niñas, los niños son el resto');
reset role;
select is((select estado::text from workshop_educadores we where we.workshop_id = current_setting('t.hoy')::bigint
              and we.educador_id = current_setting('t.maria')::bigint), 'COMPLETADO', 'con el feedback, la asignación queda completada');
select is((select estado::text from workshops where id = current_setting('t.hoy')::bigint), 'FINALIZADO',
  'y el workshop, finalizado (era su única educadora)');
select pruebas.como('30000000-0000-4000-8000-000000000011');
select throws_ok(
  format('select educador_guardar_feedback(%s, %L)', current_setting('t.hoy'),
         '{"calificacion": 9, "asistentes": 22, "ninas": 12, "participacion": "alta", "claridad": "clara"}'),
  '23514', null, 'puede corregir el feedback ya finalizado, pero con una calificación de 1 a 5');
select is(
  educador_guardar_feedback(current_setting('t.hoy')::bigint,
    '{"calificacion": 4, "asistentes": 22, "participacion": "alta", "claridad": "clara"}')->>'ninas',
  null, 'en un grupo cerrado, las niñas y los niños son opcionales: basta el total');
select is(
  educador_guardar_feedback(current_setting('t.hoy')::bigint,
    '{"calificacion": 4, "asistentes": 22, "ninos": 10, "participacion": "alta", "claridad": "clara"}')->>'ninas',
  '12', 'y con los niños, las niñas son el resto');
select throws_ok(
  format('select educador_guardar_feedback(%s, %L)', current_setting('t.hoy'),
         '{"calificacion": 4, "asistentes": 22, "ninas": 12, "ninos": 9, "participacion": "alta", "claridad": "clara"}'),
  '23514', null, 'ni con niñas y niños que no suman el total');
reset role;
update grupos_audiencia set abierto = true where nombre = 'Acceso 2.º B';
select pruebas.como('30000000-0000-4000-8000-000000000011');
select is(
  educador_guardar_feedback(current_setting('t.hoy')::bigint,
    '{"calificacion": 4, "asistentes": 150, "participacion": "alta", "claridad": "clara", "dispositivos": 9}')->>'asistentes',
  '150', 'en un grupo abierto basta el total');
select is((select (t->'cierre'->>'dispositivos')::int from jsonb_array_elements(educador_workshops()) t
            where t->>'id' = current_setting('t.hoy')), 9,
  'el educador anota en el cierre cuántos dispositivos se unieron');
select throws_ok(
  format('select educador_guardar_feedback(%s, %L)', current_setting('t.hoy'),
         '{"calificacion": 4, "asistentes": 150, "participacion": "alta", "claridad": "clara", "dispositivos": -1}'),
  '23514', null, 'nunca un número negativo');
reset role;
update grupos_audiencia set abierto = false where nombre = 'Acceso 2.º B';
select is((select dispositivos_unidos from workshop_educadores where workshop_id = current_setting('t.hoy')::bigint), 9,
  'y quedan con la ejecución');
select pruebas.como('30000000-0000-4000-8000-000000000011');

-- ── La misma persona en otra organización: solo con su invitación y su cuenta ──
-- Norte da de alta el correo de María (lo que antes bastaba para juntar los accesos, tarea 026) y le crea su invitación.
select pruebas.como('30000000-0000-4000-8000-000000000004');
insert into educadores (nombre, correo, organizacion_id) values ('María', 'maria@acc.test', current_setting('t.norte')::bigint);
select set_config('t.maria_norte', (select id from educadores where correo = 'maria@acc.test' and organizacion_id = current_setting('t.norte')::bigint)::text, true);
select set_config('t.inv_norte', educador_crear_acceso(current_setting('t.maria_norte')::bigint)->>'token', true);
select is(length(current_setting('t.inv_norte')), 48, 'quien opera Norte crea la invitación de su educadora');
reset role;
insert into workshop_educadores (workshop_id, educador_id) values (current_setting('t.taller_pedro')::bigint, current_setting('t.maria_norte')::bigint);

select pruebas.como_anon();
select is(educador_acceso(current_setting('t.inv_norte'))->>'tiene_cuenta', 'true', 'la invitación sabe que ese correo ya tiene cuenta: pedirá entrar');
-- Quien opera Norte tiene el enlace, pero no la cuenta de María: no llega a nada de Centro.
select pruebas.como('30000000-0000-4000-8000-000000000004');
select is(educador_aceptar_acceso(current_setting('t.inv_norte'))->>'error', 'otro_correo',
  'quien opera Norte no acepta por María con su propia cuenta');
select throws_ok($$ select educador_sesion() $$, '28000', null, 'y sigue sin ser educador de nadie');
select pruebas.como('30000000-0000-4000-8000-000000000011');
select is(jsonb_array_length(educador_sesion()->'organizaciones'), 1, 'mientras María no acepte, su cuenta sigue solo en Centro');
select is(
  (select count(*)::int from jsonb_array_elements(educador_workshops()) t where t->>'id' = current_setting('t.taller_pedro')),
  0, 'y no ve el taller de Norte que le asignaron');
select is(educador_aceptar_acceso(current_setting('t.inv_norte'))->>'ok', 'true', 'María entra con su cuenta y acepta');
select is(jsonb_array_length(educador_sesion()->'organizaciones'), 2, 'desde entonces su cuenta tiene sus dos organizaciones');
select is(
  (select count(distinct t->'organizacion'->>'nombre')::int from jsonb_array_elements(educador_workshops()) t),
  2, 'y sus workshops de las dos');
select is(educador_aceptar_acceso(current_setting('t.inv_norte'))->>'error', 'no_vale', 'la invitación aceptada no vale otra vez');

-- ── Lo que no puede hacer nadie sin permiso ───────────────────────────────────
select pruebas.como('30000000-0000-4000-8000-000000000011');
select throws_ok($$ select educadores_de_sesion() $$, '42501', null, 'las funciones internas no se pueden llamar');
select throws_ok($$ select usuario_de_correo('maria@acc.test') $$, '42501', null, 'ni preguntar qué correo tiene cuenta');
select throws_ok($$ select educador_cuenta_para_codigo('maria@acc.test') $$, '42501', null, 'ni si es de un educador');
select pruebas.como_anon();
select throws_ok(format('select educador_crear_acceso(%s)', current_setting('t.lucia')), '42501', null, 'anon no crea invitaciones');
select throws_ok($$ select educador_cuenta_para_codigo('maria@acc.test') $$, '42501', null, 'ni pregunta por un correo');

-- ── Admin: crear y revocar la invitación ──────────────────────────────────────
select pruebas.como('30000000-0000-4000-8000-000000000003');
insert into educadores (nombre, correo, organizacion_id) values ('Nuevo', 'nuevo@acc.test', current_setting('t.centro')::bigint);
select set_config('t.nuevo', (select id from educadores where correo = 'nuevo@acc.test')::text, true);
select is((select tiene_cuenta from educadores where id = current_setting('t.nuevo')::bigint), false, 'Admin ve que todavía no aceptó');
select is((select tiene_cuenta from educadores where id = current_setting('t.maria')::bigint), true, 'y que María sí');
select throws_ok($$ select usuario_id from educadores $$, '42501', null, 'pero no de quién es cada cuenta');
select pruebas.como('30000000-0000-4000-8000-000000000004');
select throws_ok(format('select educador_crear_acceso(%s)', current_setting('t.nuevo')), '42501', null,
  'el admin de otra organización no crea invitaciones para un educador de Acceso Centro');
select pruebas.como('30000000-0000-4000-8000-000000000003');
select set_config('t.enlace', educador_crear_acceso(current_setting('t.nuevo')::bigint)->>'token', true);
select is(length(current_setting('t.enlace')), 48, 'el colaborador de su organización sí');
select isnt((select acceso_creado_en from educadores where id = current_setting('t.nuevo')::bigint), null, 'y queda cuándo se creó');
select throws_ok(format('select educador_crear_acceso(%s)', current_setting('t.maria')), 'P0001', null,
  'a quien ya aceptó no se le crea otra: Admin no restablece el PIN de nadie');

select pruebas.como('30000000-0000-4000-8000-000000000004');
select throws_ok(format('select educador_revocar_acceso(%s)', current_setting('t.nuevo')), '42501', null,
  'el admin de otra organización no revoca la invitación');
select pruebas.como_anon();
select throws_ok(format('select educador_revocar_acceso(%s)', current_setting('t.nuevo')), '42501', null, 'anon tampoco');
select pruebas.como('30000000-0000-4000-8000-000000000003');
select lives_ok(format('select educador_revocar_acceso(%s)', current_setting('t.nuevo')), 'quien opera su organización la revoca');
select is((select acceso_token from educadores where id = current_setting('t.nuevo')::bigint), null, 'y ya no queda pendiente');
select pruebas.como_anon();
select is(educador_acceso(current_setting('t.enlace'))->>'error', 'no_vale', 'la invitación revocada no vale');

-- ── El correo es el de la cuenta ──────────────────────────────────────────────
select pruebas.como('30000000-0000-4000-8000-000000000003');
select set_config('t.enlace2', educador_crear_acceso(current_setting('t.nuevo')::bigint)->>'token', true);
update educadores set correo = 'nuevo2@acc.test' where id = current_setting('t.nuevo')::bigint;
select is((select acceso_token from educadores where id = current_setting('t.nuevo')::bigint), null,
  'si cambia el correo antes de aceptar, el enlace pendiente deja de valer: se mandó a la dirección anterior');
select throws_ok(format('update educadores set correo = %L where id = %s', 'maria2@acc.test', current_setting('t.maria')), 'P0001', null,
  'aceptada la invitación, el correo es el de su cuenta y no se cambia');
select lives_ok(format('update educadores set correo = %L, telefono = %L where id = %s', 'MARIA@acc.test', '5555', current_setting('t.maria')),
  'guardar su ficha con el mismo correo sí');

-- ── «Olvidé mi PIN»: a quién se le manda un código ────────────────────────────
select pruebas.como_servicio();
select is(educador_cuenta_para_codigo(' Maria@acc.test '), '{"existe": true, "espera": false}'::jsonb, 'a la cuenta de un educador, sí');
select is(educador_cuenta_para_codigo('a@acc.test')->>'existe', 'false', 'a una cuenta que solo entra a Admin, no');
select is(educador_cuenta_para_codigo('nadie@acc.test'), '{"existe": false, "espera": false}'::jsonb, 'a un correo sin cuenta, tampoco');
reset role;
update auth.users set recovery_sent_at = now() where id = '30000000-0000-4000-8000-000000000011';
select pruebas.como_servicio();
select is(educador_cuenta_para_codigo('maria@acc.test')->>'espera', 'true', 'entre dos códigos pasa un minuto');

-- ── Un educador apartado (activo = false) deja de entrar ──────────────────────
reset role;
update educadores set activo = false where id = current_setting('t.maria')::bigint;
select pruebas.como('30000000-0000-4000-8000-000000000011');
select is(
  (select array_agg(o->>'nombre') from jsonb_array_elements(educador_sesion()->'organizaciones') o),
  array['Acceso Norte'], 'al desactivar a María en Acceso Centro, su cuenta sigue en Norte pero ya no en Centro');
reset role;
update educadores set activo = false where id = current_setting('t.maria_norte')::bigint;
select pruebas.como('30000000-0000-4000-8000-000000000011');
select throws_ok($$ select educador_sesion() $$, '28000', null, 'apartada de las dos, su cuenta ya no entra a Educators');

-- ── Si la cuenta se borra, la invitación vuelve a quedar pendiente ────────────
reset role;
delete from auth.users where id = '30000000-0000-4000-8000-000000000013';
select is((select tiene_cuenta from educadores where id = current_setting('t.lucia')::bigint), false, 'Lucía queda sin cuenta, con su ficha y su historial');

select * from finish();
rollback;
