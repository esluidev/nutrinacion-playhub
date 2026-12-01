-- 0029: un taller se encarga a uno o varios grupos de educadores (tarea 029, Luis, 2026-12-01: «se supone que soporta
-- múltiples lugares, horarios, pero no grupos de educadores»).
--
-- Hasta aquí el grupo era una columna del taller (`workshops.educador_grupo_id`, 0022): uno solo. Ahora los grupos de un
-- taller van en `workshop_educador_grupos`, uno por fila. Las reglas de 0022 siguen, contadas sobre todos sus grupos:
--   · cada miembro activo de cualquiera de sus grupos recibe una asignación, una sola aunque esté en dos de ellos;
--   · quien entra a uno de sus grupos recibe la suya; quien sale pierde la que todavía no ha agendado, salvo que siga en
--     otro de los grupos del taller;
--   · al quitar un grupo del taller salen las asignaciones sin empezar de sus miembros que no están en otro de sus
--     grupos. Si era el último, se quedan: el taller pasa a educadores elegidos uno a uno, como antes al quitarle el
--     grupo. Borrar el grupo entero no toca los talleres;
--   · un taller archivado no cambia de grupos (salvo cuando se borra el grupo).
-- Lo que había pasa igual: cada taller con grupo lo tiene como su único grupo.

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS GRUPOS DEL TALLER
-- ═════════════════════════════════════════════════════════════════════════════
create table workshop_educador_grupos (
  workshop_id       bigint not null,
  educador_grupo_id bigint not null,
  organizacion_id   bigint not null,
  primary key (workshop_id, educador_grupo_id),
  foreign key (workshop_id, organizacion_id) references workshops (id, organizacion_id) on delete cascade,
  foreign key (educador_grupo_id, organizacion_id) references educador_grupos (id, organizacion_id) on delete cascade
);
create index on workshop_educador_grupos (educador_grupo_id);
create index on workshop_educador_grupos (organizacion_id);

-- Como los talleres: de quienes operan la organización (administradores y colaboradores).
alter table workshop_educador_grupos enable row level security;
create policy workshop_educador_grupos_acceso on workshop_educador_grupos for all to authenticated
  using (organizacion_id in (select organizaciones_opero()))
  with check (organizacion_id in (select organizaciones_opero()));
grant select, insert, update, delete on workshop_educador_grupos to anon, authenticated, service_role;

insert into workshop_educador_grupos (workshop_id, educador_grupo_id, organizacion_id)
select id, educador_grupo_id, organizacion_id from workshops where educador_grupo_id is not null;

-- ═════════════════════════════════════════════════════════════════════════════
-- FUERA LA COLUMNA
-- ═════════════════════════════════════════════════════════════════════════════
drop trigger workshops_sincroniza_grupo on workshops;
drop function workshops_sincroniza_grupo();

-- Un archivado no se toca, salvo para soltarlo de su jornada cuando se borra (`on delete set null`). Sus grupos ya no
-- son una columna: los cuida `workshop_educador_grupos_valida`.
create or replace function workshops_valida_estado()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_permitidas estado_workshop[];
begin
  if tg_op = 'INSERT' then
    if new.estado not in ('BORRADOR', 'EN_REVISION') then
      raise exception 'Un workshop nace en borrador o en revisión: se publica cuando tiene educador';
    end if;
    return new;
  end if;

  if old.estado = 'ARCHIVADO'
     and not (new.jornada_id is null and old.jornada_id is not null
              and (to_jsonb(new) - 'jornada_id') = (to_jsonb(old) - 'jornada_id')) then
    raise exception 'Un workshop archivado (descartado) no se modifica';
  end if;
  if new.estado = old.estado then
    if new.estado = 'PUBLICADO' and new.fecha_inicio is null then
      raise exception 'Un workshop publicado necesita su fecha';
    end if;
    return new;
  end if;

  v_permitidas := case old.estado
    when 'BORRADOR'    then '{EN_REVISION,PUBLICADO,ARCHIVADO}'
    when 'EN_REVISION' then '{BORRADOR,PUBLICADO,ARCHIVADO}'
    when 'PUBLICADO'   then '{FINALIZADO,CANCELADO}'
    when 'FINALIZADO'  then '{PUBLICADO,ARCHIVADO}'
    when 'CANCELADO'   then '{PUBLICADO,ARCHIVADO}'
  end::estado_workshop[];
  if not new.estado = any (v_permitidas) then
    raise exception 'Un workshop % no pasa a %', lower(old.estado::text), lower(new.estado::text);
  end if;

  if new.estado = 'PUBLICADO' then
    if new.fecha_inicio is null then
      raise exception 'Para publicar, el workshop necesita su fecha';
    end if;
    if not exists (select 1 from workshop_asignaciones where workshop_id = new.id and estado <> 'CANCELADO') then
      raise exception 'Para publicar, asigna al menos un educador';
    end if;
    if old.estado in ('FINALIZADO', 'CANCELADO') then
      if workshop_empezado(new.id) then
        raise exception 'Ya se dio (o se empezó): para repetirlo, crea uno nuevo';
      end if;
      if new.fecha_inicio < current_date then
        raise exception 'Para reprogramar, elige una fecha desde hoy';
      end if;
      new.reprogramaciones := old.reprogramaciones + 1;
      new.finalizado_en := null;
      new.cancelado_en := null;
      new.motivo_cancelacion := null;
    end if;
    new.publicado_en := coalesce(old.publicado_en, now());
  elsif new.estado = 'FINALIZADO' then
    new.finalizado_en := now();
  elsif new.estado = 'CANCELADO' then
    if workshop_empezado(new.id) then
      raise exception 'El workshop ya se empezó: no se puede cancelar';
    end if;
    new.cancelado_en := now();
  end if;
  return new;
end;
$$;

alter table workshops drop column educador_grupo_id;

-- ═════════════════════════════════════════════════════════════════════════════
-- LAS ASIGNACIONES DE SUS GRUPOS
-- ═════════════════════════════════════════════════════════════════════════════
-- Da una asignación a cada miembro activo de los grupos del taller que aún no tiene una, mientras el taller está por
-- darse. `p_grupo_id` null = de todos sus grupos.
create function workshop_asigna_grupos(p_workshop_id bigint, p_grupo_id bigint default null)
returns void
language plpgsql
security definer set search_path = public
as $$
begin
  insert into workshop_asignaciones (workshop_id, educador_id, organizacion_id)
  select distinct w.id, m.educador_id, w.organizacion_id
    from workshops w
    join workshop_educador_grupos wg on wg.workshop_id = w.id
    join educador_grupo_miembros m on m.educador_grupo_id = wg.educador_grupo_id
    join educadores e on e.id = m.educador_id
   where w.id = p_workshop_id
     and (p_grupo_id is null or wg.educador_grupo_id = p_grupo_id)
     and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
     and e.activo and e.deleted_at is null
     and not exists (select 1 from workshop_asignaciones a where a.workshop_id = w.id and a.educador_id = m.educador_id)
   order by m.educador_id;
end;
$$;

-- Un taller archivado no cambia de grupos. Cuando lo que se borra es el taller o el grupo entero (la cascada), no aplica.
create function workshop_educador_grupos_valida()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_workshop_id bigint := case when tg_op = 'DELETE' then old.workshop_id else new.workshop_id end;
begin
  if tg_op = 'DELETE' and (not exists (select 1 from workshops where id = old.workshop_id)
                           or not exists (select 1 from educador_grupos where id = old.educador_grupo_id)) then
    return old;
  end if;
  if (select estado from workshops where id = v_workshop_id) = 'ARCHIVADO' then
    raise exception 'Un workshop archivado (descartado) no se modifica';
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end;
$$;

create trigger workshop_educador_grupos_valida
  before insert or update or delete on workshop_educador_grupos
  for each row execute function workshop_educador_grupos_valida();

-- Al encargarle un grupo, sus miembros reciben su asignación. Al quitárselo, salen las asignaciones sin empezar de los
-- suyos que no están en otro de sus grupos, si le queda alguno. Si se borra el taller o el grupo entero, nada.
create function workshop_educador_grupos_asignaciones()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if tg_op in ('INSERT', 'UPDATE') then
    perform workshop_asigna_grupos(new.workshop_id, new.educador_grupo_id);
  end if;
  if tg_op in ('UPDATE', 'DELETE') then
    if not exists (select 1 from workshops where id = old.workshop_id)
       or not exists (select 1 from educador_grupos where id = old.educador_grupo_id)
       or not exists (select 1 from workshop_educador_grupos where workshop_id = old.workshop_id) then
      return null;
    end if;
    delete from workshop_asignaciones a
     using workshops w
     where w.id = a.workshop_id and a.workshop_id = old.workshop_id
       and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
       and a.iniciado_en is null
       and exists (select 1 from educador_grupo_miembros m
                    where m.educador_grupo_id = old.educador_grupo_id and m.educador_id = a.educador_id)
       and not exists (select 1 from workshop_educador_grupos wg
                         join educador_grupo_miembros m on m.educador_grupo_id = wg.educador_grupo_id
                        where wg.workshop_id = old.workshop_id and m.educador_id = a.educador_id);
  end if;
  return null;
end;
$$;

create trigger workshop_educador_grupos_asignaciones
  after insert or update or delete on workshop_educador_grupos
  for each row execute function workshop_educador_grupos_asignaciones();

-- Al volver a estar por darse (reprogramar uno finalizado o cancelado), los miembros de sus grupos que no tienen
-- asignación la reciben, como antes con su único grupo.
create function workshops_asigna_grupos()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  perform workshop_asigna_grupos(new.id);
  return null;
end;
$$;

create trigger workshops_asigna_grupos
  after update of estado on workshops
  for each row when (old.estado is distinct from new.estado)
  execute function workshops_asigna_grupos();

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS GRUPOS EN VIVO, CON VARIOS GRUPOS
-- ═════════════════════════════════════════════════════════════════════════════
-- Quien entra a un grupo recibe su asignación en los talleres de ese grupo que están por darse; quien sale pierde las que
-- todavía no tiene agendadas (sin fecha, hora, lugar o audiencia), salvo que siga en otro de los grupos del taller o que
-- fuera la última de un taller publicado. Si lo que se borra es el grupo entero (la cascada), los talleres no se tocan.
create or replace function educador_grupo_miembros_asignaciones()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if tg_op = 'DELETE' and not exists (select 1 from educador_grupos where id = old.educador_grupo_id) then
    return null;
  end if;
  if tg_op = 'INSERT' then
    insert into workshop_asignaciones (workshop_id, educador_id, organizacion_id)
    select distinct w.id, new.educador_id, w.organizacion_id
      from workshops w
      join workshop_educador_grupos wg on wg.workshop_id = w.id
      join educadores e on e.id = new.educador_id
     where wg.educador_grupo_id = new.educador_grupo_id
       and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
       and (w.fecha_fin is null or w.fecha_fin >= current_date)
       and e.activo and e.deleted_at is null
       and not exists (select 1 from workshop_asignaciones a where a.workshop_id = w.id and a.educador_id = new.educador_id);
    return null;
  end if;

  delete from workshop_asignaciones a
   using workshops w
   where w.id = a.workshop_id
     and exists (select 1 from workshop_educador_grupos wg
                  where wg.workshop_id = w.id and wg.educador_grupo_id = old.educador_grupo_id)
     and not exists (select 1 from workshop_educador_grupos wg
                       join educador_grupo_miembros m on m.educador_grupo_id = wg.educador_grupo_id
                      where wg.workshop_id = w.id and m.educador_id = old.educador_id)
     and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
     and a.educador_id = old.educador_id and a.iniciado_en is null
     and (a.fecha is null or a.hora_inicio is null or a.lugar_id is null or a.grupo_audiencia_id is null)
     and exists (select 1 from workshop_asignaciones o
                  where o.workshop_id = a.workshop_id and o.id <> a.id and o.estado <> 'CANCELADO');
  return null;
end;
$$;

-- La baja de un educador: lo de 0022, con los talleres de grupo contados por sus grupos.
create or replace function educadores_baja()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if new.deleted_at is not null and old.deleted_at is null then
    -- Con sesión de Auth, solo un administrador de la organización. Sin sesión (la base, soporte),
    -- sin esta comprobación.
    if auth.uid() is not null and new.organizacion_id not in (select mis_organizaciones()) then
      raise exception 'Solo un administrador de la organización da de baja a un educador'
        using errcode = '42501';
    end if;
    -- Como al quitarlo de un taller: un taller publicado conserva al menos un educador.
    if exists (
      select 1
        from workshop_asignaciones a
        join workshops w on w.id = a.workshop_id
       where a.educador_id = new.id and a.estado <> 'CANCELADO' and w.estado = 'PUBLICADO'
         and not exists (select 1 from workshop_asignaciones o
                          where o.workshop_id = a.workshop_id and o.educador_id <> new.id and o.estado <> 'CANCELADO')
    ) then
      raise exception 'Es el único educador de un taller publicado: asigna otro antes de darlo de baja';
    end if;
    -- Sale de sus grupos y de lo que no ha empezado en los talleres encargados a grupos: esas asignaciones eran
    -- suyas por estar en un grupo.
    delete from educador_grupo_miembros where educador_id = new.id;
    delete from workshop_asignaciones a
     using workshops w
     where w.id = a.workshop_id
       and exists (select 1 from workshop_educador_grupos wg where wg.workshop_id = w.id)
       and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
       and a.educador_id = new.id and a.iniciado_en is null;
  end if;
  return new;
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- EDUCATORS
-- ═════════════════════════════════════════════════════════════════════════════
-- Las asignaciones de los educadores de la sesión (0022). `grupoEducadores` dice sus grupos en ese taller (los del
-- taller a los que pertenece; si llegó a él uno a uno, todos los del taller), por nombre.
create or replace function educador_workshops(p_desde date default null, p_hasta date default null)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_ids bigint[] := educadores_de_sesion();
begin
  return coalesce((
    select jsonb_agg(
             jsonb_build_object(
               'id', a.id::text,
               'taller', w.id::text,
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
               'plazo', jsonb_build_object('desde', w.fecha_inicio, 'hasta', w.fecha_fin),
               'grupoEducadores', coalesce(
                 (select string_agg(g.nombre, ', ' order by g.nombre)
                    from workshop_educador_grupos wg
                    join educador_grupos g on g.id = wg.educador_grupo_id
                    join educador_grupo_miembros m on m.educador_grupo_id = g.id and m.educador_id = a.educador_id
                   where wg.workshop_id = w.id),
                 (select string_agg(g.nombre, ', ' order by g.nombre)
                    from workshop_educador_grupos wg
                    join educador_grupos g on g.id = wg.educador_grupo_id
                   where wg.workshop_id = w.id)),
               'fecha', a.fecha,
               'horaInicio', to_char(a.hora_inicio, 'HH24:MI'),
               'horaFin', to_char(a.hora_fin, 'HH24:MI'),
               'lugar', case when j.id is not null then nullif(btrim(a.espacio), '')
                             else nullif(concat_ws(' · ', la.nombre, nullif(btrim(a.espacio), '')), '') end,
               'lugarId', a.lugar_id,
               'espacio', a.espacio,
               'audienciaId', a.grupo_audiencia_id,
               'grupo', ga.nombre,
               'grupoAbierto', coalesce(ga.abierto, false),
               'asistentesEstimados', a.asistentes_estimados,
               'porAgendar', a.fecha is null or a.hora_inicio is null or a.lugar_id is null or a.grupo_audiencia_id is null,
               'fijado', jsonb_build_object(
                 'fecha', w.fecha_inicio is not null and w.fecha_inicio = w.fecha_fin,
                 'hora', w.hora_inicio is not null,
                 'lugar', w.lugar_id is not null,
                 'espacio', nullif(btrim(w.espacio), '') is not null,
                 'audiencia', w.grupo_audiencia_id is not null,
                 'asistentes', w.asistentes_estimados is not null),
               'idioma', w.idioma_contenido,
               'modalidad', lower(w.modalidad::text),
               'estadoWorkshop', lower(w.estado::text),
               'motivoCancelacion', w.motivo_cancelacion,
               'estado', lower(a.estado::text),
               'iniciadoEn', a.iniciado_en,
               'terminadoEn', a.terminado_en,
               'dispositivosUnidos', a.dispositivos_unidos,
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
                          'dispositivos', a.dispositivos_unidos)
                   from workshop_feedback f
                  where f.workshop_asignacion_id = a.id))
             order by coalesce(a.fecha, w.fecha_inicio), a.hora_inicio, a.id)
      from workshop_asignaciones a
      join workshops w on w.id = a.workshop_id
      join organizaciones o on o.id = w.organizacion_id
      join storyboards s on s.id = w.storyboard_id
      left join jornadas j on j.id = w.jornada_id
      left join lugares lj on lj.id = j.lugar_id
      left join lugares la on la.id = a.lugar_id
      left join grupos_audiencia ga on ga.id = a.grupo_audiencia_id
     where a.educador_id = any (v_ids)
       and a.estado <> 'CANCELADO'
       and w.publicado_en is not null
       and w.estado in ('PUBLICADO', 'FINALIZADO', 'CANCELADO')
       and (p_desde is null or coalesce(a.fecha, w.fecha_fin) >= p_desde)
       and (p_hasta is null or coalesce(a.fecha, w.fecha_inicio) <= p_hasta)
  ), '[]'::jsonb);
end;
$$;

-- Otra asignación suya en un taller encargado a grupos (pediatría: el mismo taller en dos clínicas). Nace por agendar.
create or replace function educador_agendar_otra(p_asignacion_id bigint)
returns bigint
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'iniciar');
  v_w          workshops;
  v_id         bigint;
begin
  select * into v_w from workshops where id = v_asignacion.workshop_id;
  if not exists (select 1 from workshop_educador_grupos where workshop_id = v_w.id) then
    raise exception 'Este taller no es de un grupo: pide otra asignación a quien lo organiza';
  end if;
  if v_w.fecha_fin < current_date then
    raise exception 'El plazo de este taller ya pasó';
  end if;
  insert into workshop_asignaciones (workshop_id, educador_id, organizacion_id)
  values (v_asignacion.workshop_id, v_asignacion.educador_id, v_asignacion.organizacion_id)
  returning id into v_id;
  return v_id;
end;
$$;
