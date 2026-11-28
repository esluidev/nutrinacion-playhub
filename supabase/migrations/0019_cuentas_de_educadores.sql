-- 0019: el educador tiene una cuenta y entra a cada organización por invitación (Luis, 2026-11-28).
--
-- Antes (0006, 0013) el educador no usaba Supabase Auth: cada organización lo daba de alta con un correo, él elegía un
-- PIN con el enlace de acceso y la base juntaba en una sesión todos los accesos del mismo correo que tuvieran el mismo
-- PIN. Que dos accesos compartan correo y PIN no prueba que sean de la misma persona: quien operaba una organización
-- podía dar de alta el correo de un educador de otra y probar PIN hasta ver sus talleres (tarea 026, S1). Además, cinco
-- PIN equivocados dejaban fuera a cualquiera 15 minutos, también a propósito.
--
-- Ahora el educador es una cuenta de Supabase Auth, la misma para todas sus organizaciones: su correo y, de contraseña,
-- su PIN de 6 dígitos. Nadie se registra solo: una organización lo invita.
--   · Admin crea la invitación: el enlace de acceso de 0013 (se envía por correo, se puede copiar, vale una vez y vence
--     a los 7 días), que puede reenviar o revocar. Ya no restablece el PIN de nadie.
--   · El enlace abre `/acceso/<token>` en Educators. Si ese correo no tiene cuenta, elige su PIN y la Edge Function
--     `crear-cuenta-educador` la crea y lo deja en la organización. Si ya la tiene (por otra organización, o porque
--     también entra a Admin), entra y acepta con `educador_aceptar_acceso`.
--   · Una invitación solo se acepta con su enlace: no aparece sola dentro de la cuenta. Así, quien abra un enlace
--     copiado y cree la cuenta de otro solo ve los talleres de la organización que lo invitó.
--   · Sin bloqueo por intentos (Luis: «es un grave error bloquear las cuentas»): queda el límite de Supabase Auth.
--   · El PIN olvidado se elige otra vez con un código que llega al correo (`enviar-codigo-pin`); cambiarlo cierra las
--     demás sesiones (Supabase Auth).
--
-- Las funciones del educador ya no reciben un token: saben quién es por la sesión (`auth.uid()`).
--
--   educador_acceso(token)                  → { ok, correo, nombre, organizacion, tiene_cuenta, expira_en }
--                                             | { ok: false, error: no_vale }
--   educador_aceptar_acceso(token)          → con sesión: { ok } | { ok: false, error: sin_sesion | no_vale | otro_correo }
--   educador_vincular_acceso(token, usuario) → solo `crear-cuenta-educador` (service_role): lo mismo, tras crear la cuenta
--   educador_cuenta_para_codigo(correo)     → solo `enviar-codigo-pin` (service_role): { existe, espera }
--   educador_sesion()                       → la ficha (0006), o error 28000 si la cuenta no es de un educador activo
--   educador_workshops(desde?, hasta?), educador_guia(workshop), educador_iniciar(workshop),
--   educador_terminar(workshop), educador_guardar_feedback(workshop, feedback): como en 0006, 0015 y 0016, sin token.

-- ═════════════════════════════════════════════════════════════════════════════
-- LO QUE SE VA: EL PIN PROPIO, SU BLOQUEO Y LAS SESIONES PROPIAS
-- ═════════════════════════════════════════════════════════════════════════════
drop function educador_entrar(text, text);
drop function educador_usar_acceso(text, text);
drop function educador_verificar_pin(text, text);
drop function educador_cambiar_pin(text, text, text);
drop function educador_sesion(text);
drop function educador_salir(text);
drop function educador_abrir_sesion(bigint[]);
drop function educador_falla(text);
drop function educador_workshops(text, date, date);
drop function educador_guia(text, bigint);
drop function educador_iniciar(text, bigint);
drop function educador_terminar(text, bigint);
drop function educador_guardar_feedback(text, bigint, jsonb);
drop function educadores_de_sesion(text);
drop table educador_sesiones;

alter table educadores drop column tiene_pin;
alter table educadores
  drop column pin_hash,
  drop column pin_intentos_fallidos,
  drop column pin_bloqueado_hasta;

-- ═════════════════════════════════════════════════════════════════════════════
-- LA CUENTA
-- ═════════════════════════════════════════════════════════════════════════════
-- La fila de `educadores` sigue siendo el educador en una organización. `usuario_id` dice de quién es: se pone al
-- aceptar la invitación; mientras es null, la invitación está pendiente (con enlace vigente o sin él). Si la cuenta se
-- borra, vuelve a quedar pendiente.
alter table educadores add column usuario_id uuid references auth.users (id) on delete set null;
alter table educadores add column tiene_cuenta boolean generated always as (usuario_id is not null) stored;

create index educadores_usuario on educadores (usuario_id) where usuario_id is not null;
-- Una persona, una vez por organización.
create unique index educadores_cuenta_por_organizacion on educadores (organizacion_id, usuario_id)
  where usuario_id is not null and deleted_at is null;

-- Admin ve si ya aceptó; de quién es la cuenta no le hace falta.
grant select (tiene_cuenta) on educadores to authenticated;

-- El correo es el de la cuenta: aceptada la invitación, no se cambia. Antes de aceptarla sí, pero el enlace pendiente
-- deja de valer: se mandó a la dirección anterior y abriría la cuenta de la nueva.
create function educadores_correo_de_la_cuenta()
returns trigger
language plpgsql
as $$
begin
  if lower(new.correo) is distinct from lower(old.correo) then
    if old.usuario_id is not null then
      raise exception 'El correo es el de su cuenta: no se cambia';
    end if;
    new.acceso_token := null;
    new.acceso_creado_en := null;
    new.acceso_expira_en := null;
    new.acceso_correo_enviado_en := null;
    new.acceso_correo_error := null;
  end if;
  return new;
end;
$$;

create trigger educadores_correo_de_la_cuenta
  before update of correo on educadores
  for each row execute function educadores_correo_de_la_cuenta();

-- ═════════════════════════════════════════════════════════════════════════════
-- AUXILIARES (internas: sin permiso de ejecución para nadie)
-- ═════════════════════════════════════════════════════════════════════════════
-- La cuenta de un correo, si existe.
create function usuario_de_correo(p_correo text)
returns uuid
language sql stable security definer set search_path = public
as $$
  select id from auth.users where lower(email) = lower(btrim(coalesce(p_correo, ''))) order by created_at limit 1
$$;

-- Los educadores (uno por organización) de quien tiene la sesión, activos y sin baja; si no hay ninguno (sin sesión, o
-- una cuenta que no es de un educador), error 28000 (Educators vuelve a «Entrar»).
create function educadores_de_sesion()
returns bigint[]
language plpgsql stable security definer set search_path = public
as $$
declare
  v_ids bigint[];
begin
  select array_agg(id) into v_ids
    from educadores
   where usuario_id = auth.uid() and activo and deleted_at is null;

  if v_ids is null then
    raise exception 'Esta cuenta no es de un educador activo' using errcode = '28000';
  end if;
  return v_ids;
end;
$$;

-- La invitación vigente de un enlace, bloqueada para aceptarla: de un educador activo, sin baja y sin cuenta todavía.
create function educador_de_acceso(p_token text)
returns educadores
language sql security definer set search_path = public
as $$
  select e.*
    from educadores e
   where e.acceso_token = p_token and p_token <> '' and e.acceso_expira_en > now()
     and e.activo and e.deleted_at is null and e.usuario_id is null
     for update
$$;

-- Deja al educador en la cuenta y gasta el enlace. Si esa cuenta ya es educador de la organización con otra ficha, la
-- invitación sobra: no se acepta.
create function educador_vincular(p_educador educadores, p_usuario_id uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  if p_educador.id is null then
    return jsonb_build_object('ok', false, 'error', 'no_vale');
  end if;
  if lower(p_educador.correo) is distinct from (select lower(email) from auth.users where id = p_usuario_id) then
    return jsonb_build_object('ok', false, 'error', 'otro_correo');
  end if;
  if exists (select 1 from educadores
              where organizacion_id = p_educador.organizacion_id and usuario_id = p_usuario_id
                and deleted_at is null and id <> p_educador.id) then
    return jsonb_build_object('ok', false, 'error', 'ya_es_educador');
  end if;

  update educadores
     set usuario_id = p_usuario_id,
         acceso_token = null,
         acceso_creado_en = null,
         acceso_expira_en = null,
         acceso_correo_enviado_en = null,
         acceso_correo_error = null
   where id = p_educador.id;
  return jsonb_build_object('ok', true);
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- LA INVITACIÓN
-- ═════════════════════════════════════════════════════════════════════════════
-- Admin: crea (o renueva) la invitación de quien todavía no la aceptó. A quien ya tiene su cuenta en la organización
-- no se le crea otra: Admin no restablece el PIN de nadie.
create or replace function educador_crear_acceso(p_educador_id bigint)
returns jsonb
language plpgsql security definer set search_path = public, extensions
as $$
declare
  v_org     bigint;
  v_usuario uuid;
  v_token   text := encode(gen_random_bytes(24), 'hex');
  v_expira  timestamptz := now() + interval '7 days';
begin
  select organizacion_id, usuario_id into v_org, v_usuario from educadores where id = p_educador_id and deleted_at is null;
  if v_org is null or v_org not in (select organizaciones_opero()) then
    raise exception 'Sin permiso sobre el educador %', p_educador_id using errcode = '42501';
  end if;
  if v_usuario is not null then
    raise exception 'Ya aceptó su invitación';
  end if;

  update educadores
     set acceso_token = v_token,
         acceso_creado_en = now(),
         acceso_expira_en = v_expira,
         acceso_correo_enviado_en = null,
         acceso_correo_error = null
   where id = p_educador_id;

  return jsonb_build_object('token', v_token, 'expira_en', v_expira);
end;
$$;

-- Educators: lo que muestra la página del enlace. `tiene_cuenta` decide qué pide: elegir un PIN, o entrar y aceptar.
create or replace function educador_acceso(p_token text)
returns jsonb
language sql stable security definer set search_path = public
as $$
  select coalesce(
    (select jsonb_build_object(
              'ok', true, 'correo', lower(e.correo), 'nombre', e.nombre, 'organizacion', o.nombre,
              'tiene_cuenta', usuario_de_correo(e.correo) is not null, 'expira_en', e.acceso_expira_en)
       from educadores e
       join organizaciones o on o.id = e.organizacion_id
      where e.acceso_token = p_token and e.acceso_expira_en > now()
        and e.activo and e.deleted_at is null and e.usuario_id is null),
    jsonb_build_object('ok', false, 'error', 'no_vale'));
$$;

-- Educators, con la sesión de quien ya tiene cuenta: acepta la invitación de su correo.
create function educador_aceptar_acceso(p_token text)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false, 'error', 'sin_sesion');
  end if;
  return educador_vincular(educador_de_acceso(coalesce(p_token, '')), auth.uid());
end;
$$;

-- `crear-cuenta-educador`, con la cuenta recién creada.
create function educador_vincular_acceso(p_token text, p_usuario_id uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  return educador_vincular(educador_de_acceso(coalesce(p_token, '')), p_usuario_id);
end;
$$;

-- `enviar-codigo-pin`: si ese correo es de la cuenta de un educador y si toca esperar (un minuto entre códigos; Auth
-- anota el último en `recovery_sent_at`).
create function educador_cuenta_para_codigo(p_correo text)
returns jsonb
language sql stable security definer set search_path = public
as $$
  select jsonb_build_object(
           'existe', coalesce(bool_or(exists (select 1 from educadores e where e.usuario_id = u.id and e.deleted_at is null)), false),
           'espera', coalesce(bool_or(u.recovery_sent_at > now() - interval '1 minute'), false))
    from auth.users u
   where u.id = usuario_de_correo(p_correo)
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- EDUCATORS: SESIÓN, WORKSHOPS, GUÍA Y FEEDBACK (0006, 0015 y 0016, sin token)
-- ═════════════════════════════════════════════════════════════════════════════
create function educador_sesion()
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
begin
  return educador_ficha(educadores_de_sesion());
end;
$$;

create function educador_workshops(p_desde date default null, p_hasta date default null)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_ids bigint[] := educadores_de_sesion();
begin
  return coalesce((
    select jsonb_agg(
             jsonb_build_object(
               'id', w.id::text,
               'titulo', nullif(btrim(w.titulo), ''),
               'storyboard', jsonb_build_object(
                 'clave', s.clave,
                 'titulo', localizado(s.titulo, w.idioma_contenido, s.idioma_principal),
                 'eje', replace(lower(s.categoria::text), '_', '-'),
                 'categoria', s.categoria,
                 'slug', s.slug,
                 'edicion', s.edicion,
                 'escenas', s.numero_escenas,
                 'duracion', s.duracion_min),
               'organizacion', jsonb_build_object('id', o.id, 'nombre', o.nombre),
               'jornada', case when j.id is null then null else jsonb_build_object(
                 'id', j.id, 'nombre', j.nombre, 'ubicacion', lj.nombre, 'fecha_inicio', j.fecha_inicio, 'fecha_fin', j.fecha_fin) end,
               'fecha', w.fecha,
               'horaInicio', to_char(w.hora_inicio, 'HH24:MI'),
               'horaFin', to_char(w.hora_fin, 'HH24:MI'),
               'lugar', case when j.id is not null then nullif(btrim(w.espacio), '')
                             else nullif(concat_ws(' · ', lw.nombre, nullif(btrim(w.espacio), '')), '') end,
               'grupo', ga.nombre,
               'grupoAbierto', coalesce(ga.abierto, false),
               'asistentesEstimados', w.asistentes_estimados,
               'idioma', w.idioma_contenido,
               'modalidad', lower(w.modalidad::text),
               'estadoWorkshop', lower(w.estado::text),
               'motivoCancelacion', w.motivo_cancelacion,
               'estado', lower(we.estado::text),
               'iniciadoEn', we.iniciado_en,
               'terminadoEn', we.terminado_en,
               'dispositivosUnidos', we.dispositivos_unidos,
               'cierre', (
                 select jsonb_build_object(
                          'calificacion', f.calificacion,
                          'asistentes', f.asistentes_reales,
                          'ninas', f.asistentes_ninas,
                          'ninos', f.asistentes_ninos,
                          'participacion', lower(f.participacion_grupo::text),
                          'claridad', lower(f.claridad_contenido::text),
                          'costo', coalesce(f.dificultades_grupo, ''),
                          'faltoMaterial', coalesce(f.material_faltante, ''),
                          'dispositivos', we.dispositivos_unidos)
                   from workshop_feedback f
                  where f.workshop_educador_id = we.id))
             order by w.fecha, w.hora_inicio)
      from workshop_educadores we
      join workshops w on w.id = we.workshop_id
      join organizaciones o on o.id = w.organizacion_id
      join storyboards s on s.id = w.storyboard_id
      left join jornadas j on j.id = w.jornada_id
      left join lugares lj on lj.id = j.lugar_id
      left join lugares lw on lw.id = w.lugar_id
      left join grupos_audiencia ga on ga.id = w.grupo_audiencia_id
     where we.educador_id = any (v_ids)
       and we.estado <> 'CANCELADO'
       and w.publicado_en is not null
       and w.estado in ('PUBLICADO', 'FINALIZADO', 'CANCELADO')
       and (p_desde is null or w.fecha >= p_desde)
       and (p_hasta is null or w.fecha <= p_hasta)
  ), '[]'::jsonb);
end;
$$;

create function educador_guia(p_workshop_id bigint)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_educadores := educador_asignacion(educadores_de_sesion(), p_workshop_id, 'ver');
  v_workshop   workshops;
  v_respaldo   idioma;
begin
  select * into v_workshop from workshops where id = v_asignacion.workshop_id;
  select idioma_principal into v_respaldo from storyboards where id = v_workshop.storyboard_id;
  return coalesce((
    select jsonb_object_agg(ge.carpeta, jsonb_strip_nulls(jsonb_build_object(
             'order',       ge.orden,
             'title',       localizado(ge.titulo, v_workshop.idioma_contenido, v_respaldo),
             'verb',        localizado(ge.verbo, v_workshop.idioma_contenido, v_respaldo),
             'subtitle',    localizado(ge.subtitulo, v_workshop.idioma_contenido, v_respaldo),
             'description', localizado(ge.descripcion, v_workshop.idioma_contenido, v_respaldo),
             'objective',   localizado(ge.objetivo, v_workshop.idioma_contenido, v_respaldo),
             'pedagogy',    localizado(ge.pedagogia, v_workshop.idioma_contenido, v_respaldo),
             'questions',   localizado(ge.preguntas, v_workshop.idioma_contenido, v_respaldo),
             'psychology',  localizado(ge.psicologia, v_workshop.idioma_contenido, v_respaldo),
             'science',     localizado(ge.cientifico, v_workshop.idioma_contenido, v_respaldo),
             'notDoing',    localizado(ge.no_hace, v_workshop.idioma_contenido, v_respaldo),
             'tips',        localizado(ge.consejos, v_workshop.idioma_contenido, v_respaldo),
             'mechanic',    localizado(ge.mecanica, v_workshop.idioma_contenido, v_respaldo),
             'material',    localizado(ge.material, v_workshop.idioma_contenido, v_respaldo))))
      from guia_escenas ge
      join guias g on g.id = ge.guia_id
     where g.storyboard_id = v_workshop.storyboard_id
  ), '{}'::jsonb);
end;
$$;

create function educador_iniciar(p_workshop_id bigint)
returns jsonb
language plpgsql security definer set search_path = public, extensions
as $$
declare
  v_asignacion workshop_educadores := educador_asignacion(educadores_de_sesion(), p_workshop_id, 'iniciar');
  v_llave      text := encode(gen_random_bytes(24), 'hex');
  v_codigo     text;
begin
  update workshop_educadores
     set iniciado_en = coalesce(iniciado_en, now()),
         estado = case when estado = 'PENDIENTE' then 'EN_CURSO'::estado_asignacion else estado end
   where id = v_asignacion.id;

  update workshop_conexiones set llave_hash = encode(digest(v_llave, 'sha256'), 'hex')
   where workshop_id = p_workshop_id and cerrada_en is null
  returning codigo into v_codigo;

  while v_codigo is null loop
    begin
      insert into workshop_conexiones (codigo, llave_hash, workshop_id, organizacion_id)
      values (conexion_codigo_nuevo(), encode(digest(v_llave, 'sha256'), 'hex'), p_workshop_id, v_asignacion.organizacion_id)
      returning codigo into v_codigo;
    exception when unique_violation then
      -- Ese código ya lo tiene otro taller en curso, o esta conexión se abrió a la vez en otra
      -- pantalla: se toma la abierta o se prueba otro código.
      update workshop_conexiones set llave_hash = encode(digest(v_llave, 'sha256'), 'hex')
       where workshop_id = p_workshop_id and cerrada_en is null
      returning codigo into v_codigo;
    end;
  end loop;

  return jsonb_build_object('codigo', v_codigo, 'llave', v_llave);
end;
$$;

create function educador_terminar(p_workshop_id bigint)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_educadores := educador_asignacion(educadores_de_sesion(), p_workshop_id, 'feedback');
  v_unidos     int;
begin
  -- Los dispositivos conectados al terminar, según la pantalla del educador (Luis, 2026-11-26): no todos los que alguna
  -- vez se aprobaron, que contaban también al quitado, al que se fue antes y al que salió y volvió a entrar como otro.
  -- Se cuentan antes de cerrar la conexión, que les cierra el tiempo.
  select count(*) filter (where p.estado = 'APROBADO' and p.conectado_desde is not null) into v_unidos
    from workshop_conexion_participantes p
   where p.workshop_conexion_id = (select id from workshop_conexiones where workshop_id = p_workshop_id
                                    order by abierta_en desc, id desc limit 1);
  perform workshop_cierra_conexion(p_workshop_id);
  update workshop_educadores
     set iniciado_en = coalesce(iniciado_en, now()),
         terminado_en = now(),
         dispositivos_unidos = coalesce(nullif(v_unidos, 0), dispositivos_unidos)
   where id = v_asignacion.id;
end;
$$;

create function educador_guardar_feedback(p_workshop_id bigint, p_feedback jsonb)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_educadores := educador_asignacion(educadores_de_sesion(), p_workshop_id, 'feedback');
  v_feedback   workshop_feedback;
  v_total      int := (p_feedback->>'asistentes')::int;
  v_ninas      int := coalesce((p_feedback->>'ninas')::int, v_total - (p_feedback->>'ninos')::int);
  v_ninos      int := coalesce((p_feedback->>'ninos')::int, v_total - v_ninas);
begin
  insert into workshop_feedback (workshop_educador_id, calificacion, asistentes_reales, asistentes_ninas, asistentes_ninos,
                                 participacion_grupo, claridad_contenido, dificultades_grupo, material_faltante)
  values (
    v_asignacion.id,
    (p_feedback->>'calificacion')::int,
    v_total,
    v_ninas,
    v_ninos,
    upper(p_feedback->>'participacion')::participacion_grupo,
    upper(p_feedback->>'claridad')::claridad_contenido,
    nullif(left(trim(p_feedback->>'costo'), 2000), ''),
    nullif(left(trim(p_feedback->>'faltoMaterial'), 2000), ''))
  on conflict (workshop_educador_id) do update
     set calificacion = excluded.calificacion,
         asistentes_reales = excluded.asistentes_reales,
         asistentes_ninas = excluded.asistentes_ninas,
         asistentes_ninos = excluded.asistentes_ninos,
         participacion_grupo = excluded.participacion_grupo,
         claridad_contenido = excluded.claridad_contenido,
         dificultades_grupo = excluded.dificultades_grupo,
         material_faltante = excluded.material_faltante
  returning * into v_feedback;

  update workshop_educadores set dispositivos_unidos = (p_feedback->>'dispositivos')::int where id = v_asignacion.id;

  return jsonb_build_object(
    'calificacion', v_feedback.calificacion,
    'asistentes', v_feedback.asistentes_reales,
    'ninas', v_feedback.asistentes_ninas,
    'ninos', v_feedback.asistentes_ninos,
    'participacion', lower(v_feedback.participacion_grupo::text),
    'claridad', lower(v_feedback.claridad_contenido::text),
    'costo', coalesce(v_feedback.dificultades_grupo, ''),
    'faltoMaterial', coalesce(v_feedback.material_faltante, ''),
    'dispositivos', (p_feedback->>'dispositivos')::int);
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- PLATFORM: «educadores sin acceso» son los que no han aceptado su invitación
-- ═════════════════════════════════════════════════════════════════════════════
CREATE OR REPLACE FUNCTION public.platform_uso(p_organizacion_id bigint DEFAULT NULL::bigint)
 RETURNS TABLE(organizacion_id bigint, educadores integer, personalizados integer, talleres integer, jornadas integer, educadores_sin_acceso integer, talleres_proximos integer, ultima_actividad timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
#variable_conflict use_column
begin
  if not es_superadmin() then
    raise exception 'Solo el superadmin' using errcode = '42501';
  end if;
  return query
  select o.id,
         (select count(*)::int from educadores e where e.organizacion_id = o.id and e.deleted_at is null),
         (select count(*)::int from storyboards s where s.organizacion_id = o.id),
         (select count(*)::int from workshops w where w.organizacion_id = o.id),
         (select count(*)::int from jornadas j where j.organizacion_id = o.id),
         -- Soporte: educadores que aún no aceptaron su invitación, lo programado y el último movimiento.
         (select count(*)::int from educadores e where e.organizacion_id = o.id and e.deleted_at is null and e.usuario_id is null),
         (select count(*)::int from workshops w where w.organizacion_id = o.id and w.estado = 'PUBLICADO' and w.fecha >= current_date),
         (select max(x) from (
            select max(w.created_at) as x from workshops w where w.organizacion_id = o.id
            union all
            select max(we.iniciado_en) from workshop_educadores we where we.organizacion_id = o.id
            union all
            select max(j.created_at) from jornadas j where j.organizacion_id = o.id
            union all
            select max(e.created_at) from educadores e where e.organizacion_id = o.id
          ) u)
    from organizaciones o
   where p_organizacion_id is null or o.id = p_organizacion_id;
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS CORREOS
-- ═════════════════════════════════════════════════════════════════════════════
-- La invitación (`enviar-acceso-educador`: {nombre}, {org}, {expira}) es la misma tenga o no cuenta: la página del
-- enlace decide qué pedir. El enlace para un PIN nuevo deja de existir.
update plantillas_correo
   set nombre = 'Invitación de educador',
       asunto = '{"es":"{org} te invitó como educador","en":"{org} invited you as an educator"}',
       cuerpo = '{"es":"Hola, {nombre}:\n\n{org} te invitó a dar sus talleres como educador.\n\nAbre el enlace para aceptar. Si es tu primera vez, elegirás tu PIN de 6 dígitos: con tu correo y ese PIN entrarás a Educators. El enlace vence el {expira}.","en":"Hello, {nombre}:\n\n{org} invited you to run its workshops as an educator.\n\nOpen the link to accept. If it is your first time, you will choose your 6-digit PIN: you will sign in to Educators with your email and that PIN. The link expires on {expira}."}',
       cta_label = '{"es":"Aceptar Invitación","en":"Accept Invitation"}'
 where clave = 'acceso_educador';

delete from plantillas_correo where clave = 'acceso_educador_pin';

-- `enviar-codigo-pin` conoce {codigo}. Sin botón: el código se escribe en Educators.
insert into plantillas_correo (clave, nombre, asunto, cuerpo, cta_label) values
  ('codigo_pin_educador', 'Código para un PIN nuevo de educador',
   '{"es":"Tu código de Educators: {codigo}","en":"Your Educators code: {codigo}"}',
   '{"es":"Hola:\n\nEscribe este código en Educators para elegir un PIN nuevo:\n\n{codigo}\n\nTu PIN actual sigue valiendo hasta que elijas otro. Si no lo pediste, ignora este correo.","en":"Hello:\n\nEnter this code in Educators to choose a new PIN:\n\n{codigo}\n\nYour current PIN keeps working until you choose another. If you did not ask for it, ignore this email."}',
   null);

-- ═════════════════════════════════════════════════════════════════════════════
-- PERMISOS DE EJECUCIÓN
-- ═════════════════════════════════════════════════════════════════════════════
do $$
declare f text;
begin
  -- Internas: nadie las llama por la API.
  foreach f in array array[
    'educadores_correo_de_la_cuenta()', 'usuario_de_correo(text)', 'educadores_de_sesion()',
    'educador_de_acceso(text)', 'educador_vincular(educadores, uuid)'
  ] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;

  -- Educators, con la sesión de la cuenta.
  foreach f in array array[
    'educador_aceptar_acceso(text)', 'educador_sesion()',
    'educador_workshops(date, date)', 'educador_guia(bigint)',
    'educador_iniciar(bigint)', 'educador_terminar(bigint)',
    'educador_guardar_feedback(bigint, jsonb)'
  ] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;

  -- Las Edge Functions, con la service role.
  foreach f in array array['educador_vincular_acceso(text, uuid)', 'educador_cuenta_para_codigo(text)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end $$;
