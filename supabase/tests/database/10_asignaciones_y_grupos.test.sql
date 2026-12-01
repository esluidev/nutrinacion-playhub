-- Las asignaciones de los talleres y los talleres para un grupo (0022, tarea 028): cada asignación es un educador con
-- su fecha, su hora, su lugar y su audiencia; lo que el taller fija lo toman todas; un taller encargado a un grupo da
-- una a cada miembro activo, que la agenda en Educators dentro del plazo; nadie tiene dos que se crucen; cada una
-- tiene su QR y su cierre; y el reporte suma los turnos de un taller abierto. No usa el seed: crea sus propios datos
-- (prefijo «As», correos @as.test) en una transacción que se deshace.
begin;
create extension if not exists pgtap with schema extensions;
select plan(43);

create schema pruebas;
grant usage on schema pruebas to anon, authenticated;

create function pruebas.como(p_usuario uuid) returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', p_usuario, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end $$;

-- La asignación de un educador en un taller (la primera), sin la RLS.
create function pruebas.asig(p_taller text, p_correo text) returns bigint language sql security definer as $$
  select a.id from workshop_asignaciones a join educadores e on e.id = a.educador_id
   where a.workshop_id = current_setting(p_taller)::bigint and e.correo = p_correo
   order by a.id limit 1
$$;
create function pruebas.fila(p_id bigint) returns workshop_asignaciones language sql security definer as $$
  select * from workshop_asignaciones where id = p_id
$$;
grant execute on all functions in schema pruebas to authenticated;

-- ── Datos propios ─────────────────────────────────────────────────────────────
insert into organizaciones (nombre, paises) values ('As Ministerio', '{GT}');
insert into organizacion_licencias (organizacion_id, fecha_inicio) select id, current_date - 30 from organizaciones where nombre = 'As Ministerio';
select set_config('t.org', (select id from organizaciones where nombre = 'As Ministerio')::text, true);

-- …01 admin · …11 Ana · …12 Beto · …13 Dora · …14 Eva (educadoras y educadores con cuenta, 0019)
insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', v.id, 'authenticated', 'authenticated', v.email, v.app, '{}', now(), now()
  from (values
    ('a0000000-0000-4000-8000-000000000001'::uuid, 'admin@as.test',
      jsonb_build_object('role', 'ADMIN', 'titular', true, 'organizacion_id', current_setting('t.org')::bigint)),
    ('a0000000-0000-4000-8000-000000000011'::uuid, 'ana@as.test', '{}'::jsonb),
    ('a0000000-0000-4000-8000-000000000012'::uuid, 'beto@as.test', '{}'::jsonb),
    ('a0000000-0000-4000-8000-000000000013'::uuid, 'dora@as.test', '{}'::jsonb),
    ('a0000000-0000-4000-8000-000000000014'::uuid, 'eva@as.test', '{}'::jsonb)
  ) as v (id, email, app);

insert into storyboards (clave, slug, titulo, categoria, subcategoria, edicion, idiomas, duracion_min, numero_escenas, estado_publicacion, paises_disponibles)
values ('e0000000-0000-4000-8000-000000000001', 'as-huevo', '{"es":"El huevo"}', 'ALIMENTACION', 'NUTRIENTES', 'KIDS', '{es}', 30, 4, 'PUBLICADO', '{GT}');
select set_config('t.sb', (select id from storyboards where slug = 'as-huevo')::text, true);

insert into lugares (nombre, activo, organizacion_id) values
  ('As Escuela A', true, current_setting('t.org')::bigint),
  ('As Escuela B', true, current_setting('t.org')::bigint),
  ('As Retirada', false, current_setting('t.org')::bigint),
  ('As Feria', true, current_setting('t.org')::bigint);
select set_config('t.escuela_a', (select id from lugares where nombre = 'As Escuela A')::text, true);
select set_config('t.escuela_b', (select id from lugares where nombre = 'As Escuela B')::text, true);
select set_config('t.retirada', (select id from lugares where nombre = 'As Retirada')::text, true);
select set_config('t.feria', (select id from lugares where nombre = 'As Feria')::text, true);
insert into grupos_audiencia (nombre, organizacion_id) values ('As Parvularia 4', current_setting('t.org')::bigint);
select set_config('t.p4', (select id from grupos_audiencia where nombre = 'As Parvularia 4')::text, true);
select set_config('t.publico', (select id from grupos_audiencia where organizacion_id = current_setting('t.org')::bigint and publico_general)::text, true);

-- Carla está apartada (activo = false): no recibe talleres.
insert into educadores (nombre, apellido, correo, usuario_id, activo, organizacion_id) values
  ('Ana', 'Ruiz', 'ana@as.test', 'a0000000-0000-4000-8000-000000000011', true, current_setting('t.org')::bigint),
  ('Beto', 'Paz', 'beto@as.test', 'a0000000-0000-4000-8000-000000000012', true, current_setting('t.org')::bigint),
  ('Carla', 'Soto', 'carla@as.test', null, false, current_setting('t.org')::bigint),
  ('Dora', 'Gil', 'dora@as.test', 'a0000000-0000-4000-8000-000000000013', true, current_setting('t.org')::bigint),
  ('Eva', 'Mora', 'eva@as.test', 'a0000000-0000-4000-8000-000000000014', true, current_setting('t.org')::bigint);
insert into educador_grupos (nombre, organizacion_id) values ('As Parvularia 4', current_setting('t.org')::bigint);
select set_config('t.grupo', (select id from educador_grupos where nombre = 'As Parvularia 4')::text, true);
insert into educador_grupo_miembros (educador_grupo_id, educador_id)
select current_setting('t.grupo')::bigint, id from educadores where correo in ('ana@as.test', 'beto@as.test', 'carla@as.test', 'eva@as.test');

-- ── Encargar el taller al grupo ───────────────────────────────────────────────
-- El admin fija la audiencia y deja el día (en una semana), la hora y el lugar a cada uno.
select pruebas.como('a0000000-0000-4000-8000-000000000001');
insert into workshops (titulo, fecha_inicio, fecha_fin, idioma_contenido, storyboard_id, organizacion_id, grupo_audiencia_id)
values ('As El huevo', current_date + 1, current_date + 7, 'es', current_setting('t.sb')::bigint, current_setting('t.org')::bigint,
        current_setting('t.p4')::bigint);
select set_config('t.w', (select id from workshops where titulo = 'As El huevo')::text, true);
insert into workshop_educador_grupos (workshop_id, educador_grupo_id, organizacion_id)
values (current_setting('t.w')::bigint, current_setting('t.grupo')::bigint, current_setting('t.org')::bigint);
select is((select array_agg(e.nombre order by e.nombre) from workshop_asignaciones a join educadores e on e.id = a.educador_id
            where a.workshop_id = current_setting('t.w')::bigint),
  array['Ana', 'Beto', 'Eva'], 'cada miembro activo del grupo recibe su asignación (Carla, apartada, no)');
select is((select count(*)::int from workshop_asignaciones where workshop_id = current_setting('t.w')::bigint
            and grupo_audiencia_id = current_setting('t.p4')::bigint and fecha is null), 3,
  'todas toman la audiencia fijada; la fecha queda por agendar (el plazo es de varios días)');
select lives_ok(format($$ update workshops set estado = 'PUBLICADO' where id = %s $$, current_setting('t.w')),
  'se publica con su plazo y sus asignaciones por agendar');
select throws_ok(format($$ update workshop_asignaciones set fecha = current_date + 9 where id = %s $$, pruebas.asig('t.w', 'eva@as.test')),
  'P0001', null, 'una fecha fuera del plazo no vale');

-- ── Ana agenda la suya en Educators ───────────────────────────────────────────
select pruebas.como('a0000000-0000-4000-8000-000000000011');
select set_config('t.ana', pruebas.asig('t.w', 'ana@as.test')::text, true);
select is((select (t->>'porAgendar') || ' ' || (t->'fijado'->>'audiencia') || ' ' || (t->'fijado'->>'fecha') || ' ' || (t->'plazo'->>'hasta')
             from jsonb_array_elements(educador_workshops()) t where t->>'id' = current_setting('t.ana')),
  'true true false ' || (current_date + 7), 'Educators la ve por agendar, con lo que fija el taller y su plazo');
select is((select t->>'grupoEducadores' from jsonb_array_elements(educador_workshops()) t where t->>'id' = current_setting('t.ana')),
  'As Parvularia 4', 'y con su grupo');
select throws_ok(format('select educador_iniciar(%s)', current_setting('t.ana')), 'P0001', null,
  'sin agendar no se empieza');
select is((select jsonb_array_length(o->'lugares') || ' ' || (o->'audiencias' @> jsonb_build_array(jsonb_build_object('id', current_setting('t.p4')::bigint)))
             from (select educador_lugares_y_audiencias(current_setting('t.ana')::bigint) as o) x),
  '3 true', 'para agendar ve los lugares activos de la organización y sus audiencias');
select throws_ok(format($$ select educador_agendar(%s, %L) $$, current_setting('t.ana'),
                        jsonb_build_object('fecha', current_date + 2, 'horaInicio', '08:00', 'lugarId', current_setting('t.retirada'))),
  'P0001', null, 'un lugar retirado no se elige');
select lives_ok(format($$ select educador_agendar(%s, %L) $$, current_setting('t.ana'),
                       jsonb_build_object('fecha', current_date + 2, 'horaInicio', '08:00', 'lugarId', current_setting('t.escuela_a'),
                                          'espacio', 'Salón de clase', 'audienciaId', current_setting('t.publico'), 'asistentesEstimados', 22)),
  'Ana agenda su día, su hora, su escuela y su salón');
select is((select fecha || ' ' || hora_inicio || '-' || hora_fin || ' ' || (grupo_audiencia_id = current_setting('t.p4')::bigint) || ' ' || asistentes_estimados
             from pruebas.fila(current_setting('t.ana')::bigint)),
  (current_date + 2) || ' 08:00:00-08:30:00 true 22',
  'la hora de fin sale de la duración y la audiencia fijada no se cambia');
select is((select t->>'porAgendar' from jsonb_array_elements(educador_workshops()) t where t->>'id' = current_setting('t.ana')),
  'false', 'ya no está por agendar');

-- ── Otra asignación suya (dos clínicas) y los cruces ──────────────────────────
select set_config('t.ana2', educador_agendar_otra(current_setting('t.ana')::bigint)::text, true);
select isnt(current_setting('t.ana2'), current_setting('t.ana'), 'Ana pide otra asignación en el mismo taller');
select throws_ok(format($$ select educador_agendar(%s, %L) $$, current_setting('t.ana2'),
                        jsonb_build_object('fecha', current_date + 2, 'horaInicio', '08:15', 'lugarId', current_setting('t.escuela_b'))),
  'P0001', 'Ana Ruiz ya tiene otro taller el ' || to_char(current_date + 2, 'DD/MM/YYYY') || ' de 08:00 a 08:30',
  'no puede estar en dos sitios a la vez');
select lives_ok(format($$ select educador_agendar(%s, %L) $$, current_setting('t.ana2'),
                       jsonb_build_object('fecha', current_date + 2, 'horaInicio', '10:00', 'lugarId', current_setting('t.escuela_b'))),
  'a las 10, en la otra escuela, sí');
select lives_ok(format('select educador_quitar_asignacion(%s)', current_setting('t.ana2')), 'quita la que le sobra');
select throws_ok(format('select educador_quitar_asignacion(%s)', current_setting('t.ana')), 'P0001', null,
  'pero no la única: eso lo decide quien organiza');

-- ── Cada asignación, su QR ────────────────────────────────────────────────────
select set_config('t.codigo_ana', educador_iniciar(current_setting('t.ana')::bigint)->>'codigo', true);
select matches(current_setting('t.codigo_ana'), '^[A-HJKMNP-Z2-9]{6}$', 'Ana empieza la suya y abre su conexión');
select pruebas.como('a0000000-0000-4000-8000-000000000001');
select throws_ok(format($$ update workshops set estado = 'BORRADOR' where id = %s $$, current_setting('t.w')),
  'P0001', 'Ya se empezó: no vuelve a borrador ni a revisión', 'empezado, ya no vuelve a borrador (0030)');
select pruebas.como('a0000000-0000-4000-8000-000000000011');
select throws_ok(format($$ select educador_agendar(%s, %L) $$, current_setting('t.ana'),
                        jsonb_build_object('fecha', current_date + 3, 'horaInicio', '08:00', 'lugarId', current_setting('t.escuela_a'))),
  'P0001', null, 'lo empezado ya no se mueve');
select pruebas.como('a0000000-0000-4000-8000-000000000012');
select set_config('t.beto', pruebas.asig('t.w', 'beto@as.test')::text, true);
select throws_ok(format('select educador_iniciar(%s)', current_setting('t.ana')), '42501', null,
  'Beto no toca la asignación de Ana');
select lives_ok(format($$ select educador_agendar(%s, %L) $$, current_setting('t.beto'),
                       jsonb_build_object('fecha', current_date + 2, 'horaInicio', '08:00', 'lugarId', current_setting('t.escuela_b'))),
  'Beto agenda la suya a la misma hora en otra escuela');
select isnt(educador_iniciar(current_setting('t.beto')::bigint)->>'codigo', current_setting('t.codigo_ana'),
  'y su taller tiene su propio código');

-- ── Los miembros, en vivo ─────────────────────────────────────────────────────
reset role;
insert into educador_grupo_miembros (educador_grupo_id, educador_id)
select current_setting('t.grupo')::bigint, id from educadores where correo = 'dora@as.test';
select is((select count(*)::int from workshop_asignaciones a join educadores e on e.id = a.educador_id
            where a.workshop_id = current_setting('t.w')::bigint and e.correo = 'dora@as.test'), 1,
  'Dora entra al grupo y recibe su asignación por agendar');
delete from educador_grupo_miembros where educador_id = (select id from educadores where correo = 'dora@as.test');
select is((select count(*)::int from workshop_asignaciones a join educadores e on e.id = a.educador_id
            where a.workshop_id = current_setting('t.w')::bigint and e.correo = 'dora@as.test'), 0,
  'y al salir pierde la que no había agendado');
delete from educador_grupo_miembros where educador_id = (select id from educadores where correo = 'beto@as.test');
select is((select count(*)::int from workshop_asignaciones where id = current_setting('t.beto')::bigint), 1,
  'quien sale conserva lo que ya agendó');

-- ── Lo fijado en el taller pasa a lo que no ha empezado ───────────────────────
select pruebas.como('a0000000-0000-4000-8000-000000000001');
select lives_ok(format($$ update workshops set espacio = 'Patio' where id = %s $$, current_setting('t.w')),
  'el admin fija el espacio para todos');
select is((select array_agg(coalesce(espacio, '-') order by id) from workshop_asignaciones
            where id in (current_setting('t.ana')::bigint, pruebas.asig('t.w', 'eva@as.test'))),
  array['Salón de clase', 'Patio'], 'lo toma la de Eva; la de Ana, ya empezada, se queda como se dio');
select throws_ok(format($$ update workshops set fecha_inicio = current_date + 4, fecha_fin = current_date + 7 where id = %s $$, current_setting('t.w')),
  'P0001', null, 'el plazo no deja fuera lo que ya se dio');

-- ── El reporte: una fila por asignación, lo que está sin agendar y los turnos de un taller abierto ─
-- La feria: el admin fija el lugar, el día y «Público general»; Ana y Beto agendan sus turnos.
reset role;
insert into educador_grupo_miembros (educador_grupo_id, educador_id)
select current_setting('t.grupo')::bigint, id from educadores where correo = 'beto@as.test';
select pruebas.como('a0000000-0000-4000-8000-000000000001');
insert into workshops (titulo, fecha_inicio, fecha_fin, idioma_contenido, storyboard_id, organizacion_id, lugar_id, grupo_audiencia_id)
values ('As Feria', current_date + 5, current_date + 5, 'es', current_setting('t.sb')::bigint, current_setting('t.org')::bigint,
        current_setting('t.feria')::bigint, current_setting('t.publico')::bigint);
select set_config('t.feria_w', (select id from workshops where titulo = 'As Feria')::text, true);
insert into workshop_educador_grupos (workshop_id, educador_grupo_id, organizacion_id)
values (current_setting('t.feria_w')::bigint, current_setting('t.grupo')::bigint, current_setting('t.org')::bigint);
update workshops set estado = 'PUBLICADO' where id = current_setting('t.feria_w')::bigint;
select pruebas.como('a0000000-0000-4000-8000-000000000011');
select educador_agendar(pruebas.asig('t.feria_w', 'ana@as.test'), jsonb_build_object('horaInicio', '09:00'));
select educador_guardar_feedback(pruebas.asig('t.feria_w', 'ana@as.test'),
  '{"calificacion":5,"asistentes":40,"participacion":"alta","claridad":"clara"}');
select pruebas.como('a0000000-0000-4000-8000-000000000012');
select educador_agendar(pruebas.asig('t.feria_w', 'beto@as.test'), jsonb_build_object('horaInicio', '11:00'));
select educador_guardar_feedback(pruebas.asig('t.feria_w', 'beto@as.test'),
  '{"calificacion":4,"asistentes":30,"participacion":"media","claridad":"clara"}');
select pruebas.como('a0000000-0000-4000-8000-000000000001');
select set_config('t.r', reporte_talleres(current_setting('t.org')::bigint, current_date, current_date + 10)::text, true);
select is((select (r->'resumen'->>'asistencias_abiertos') || ' ' || (r->'resumen'->>'realizados') from (select current_setting('t.r')::jsonb as r) x),
  '70 2', 'los dos turnos de la feria se suman');
select is((select r->'resumen'->>'sin_agendar' from (select current_setting('t.r')::jsonb as r) x),
  '2', 'y dice cuántas asignaciones siguen sin agendar (Eva en el taller y en la feria)');
select is((select count(*)::int from jsonb_array_elements(current_setting('t.r')::jsonb->'talleres') t
            where (t->>'workshop_id')::bigint = current_setting('t.feria_w')::bigint), 2,
  'una fila por asignación, con su taller');
select is((select r->'alcance'->>'total' from (select current_setting('t.r')::jsonb as r) x),
  '0', 'el público general cuenta asistencias, no alcance');

-- ── Varios grupos en un taller (0029) ─────────────────────────────────────────
-- Pediatría: Ana (también en Parvularia 4) y Dora.
reset role;
insert into educador_grupos (nombre, organizacion_id) values ('As Pediatría', current_setting('t.org')::bigint);
select set_config('t.grupo2', (select id from educador_grupos where nombre = 'As Pediatría')::text, true);
insert into educador_grupo_miembros (educador_grupo_id, educador_id)
select current_setting('t.grupo2')::bigint, id from educadores where correo in ('ana@as.test', 'dora@as.test');
select pruebas.como('a0000000-0000-4000-8000-000000000001');
insert into workshops (titulo, fecha_inicio, fecha_fin, idioma_contenido, storyboard_id, organizacion_id, grupo_audiencia_id)
values ('As Dos grupos', current_date + 1, current_date + 7, 'es', current_setting('t.sb')::bigint, current_setting('t.org')::bigint,
        current_setting('t.p4')::bigint);
select set_config('t.w2', (select id from workshops where titulo = 'As Dos grupos')::text, true);
select lives_ok(format($$ insert into workshop_educador_grupos (workshop_id, educador_grupo_id, organizacion_id) values (%1$s, %2$s, %4$s), (%1$s, %3$s, %4$s) $$,
                       current_setting('t.w2'), current_setting('t.grupo'), current_setting('t.grupo2'), current_setting('t.org')),
  'el taller se encarga a los dos grupos');
select is((select array_agg(e.nombre order by e.nombre) from workshop_asignaciones a join educadores e on e.id = a.educador_id
            where a.workshop_id = current_setting('t.w2')::bigint),
  array['Ana', 'Beto', 'Dora', 'Eva'], 'cada miembro activo de los dos recibe una sola asignación (Ana está en los dos)');
select lives_ok(format($$ delete from workshop_educador_grupos where workshop_id = %s and educador_grupo_id = %s $$,
                       current_setting('t.w2'), current_setting('t.grupo')),
  'se le quita Parvularia 4');
select is((select array_agg(e.nombre order by e.nombre) from workshop_asignaciones a join educadores e on e.id = a.educador_id
            where a.workshop_id = current_setting('t.w2')::bigint),
  array['Ana', 'Dora'], 'salen los que solo estaban en Parvularia 4; Ana, que sigue en Pediatría, se queda');
insert into workshop_educador_grupos (workshop_id, educador_grupo_id, organizacion_id)
values (current_setting('t.w2')::bigint, current_setting('t.grupo')::bigint, current_setting('t.org')::bigint);
reset role;
delete from educador_grupo_miembros
 where educador_grupo_id = current_setting('t.grupo2')::bigint and educador_id = (select id from educadores where correo = 'ana@as.test');
select is((select count(*)::int from workshop_asignaciones a join educadores e on e.id = a.educador_id
            where a.workshop_id = current_setting('t.w2')::bigint and e.correo = 'ana@as.test'), 1,
  'Ana sale de Pediatría, pero sigue en Parvularia 4: conserva la suya');
select pruebas.como('a0000000-0000-4000-8000-000000000001');
delete from workshop_educador_grupos where workshop_id = current_setting('t.w2')::bigint;
select is((select count(*)::int from workshop_asignaciones where workshop_id = current_setting('t.w2')::bigint), 4,
  'sin ningún grupo, sus asignaciones se quedan (pasa a educadores uno a uno)');
update workshops set estado = 'ARCHIVADO' where id = current_setting('t.w2')::bigint;
select throws_ok(format($$ insert into workshop_educador_grupos (workshop_id, educador_grupo_id, organizacion_id) values (%s, %s, %s) $$,
                        current_setting('t.w2'), current_setting('t.grupo2'), current_setting('t.org')),
  'P0001', null, 'un taller archivado no cambia de grupos');

-- ── Borrar el grupo no toca los talleres ──────────────────────────────────────
select set_config('t.antes', (select count(*)::text from workshop_asignaciones where workshop_id = current_setting('t.w')::bigint), true);
select lives_ok(format($$ delete from educador_grupos where id = %s $$, current_setting('t.grupo')), 'se borra el grupo');
select is((select count(*)::int from workshop_educador_grupos where workshop_id = current_setting('t.w')::bigint), 0, 'el taller se queda sin grupo');
select is((select count(*)::text from workshop_asignaciones where workshop_id = current_setting('t.w')::bigint), current_setting('t.antes'),
  'y con todas sus asignaciones');

select * from finish();
rollback;
