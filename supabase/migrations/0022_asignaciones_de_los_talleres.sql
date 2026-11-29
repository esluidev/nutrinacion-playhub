-- 0022: las asignaciones de los talleres y los talleres para un grupo (tarea 028, Luis, 2026-11-29).
--
-- Hasta aquí un taller era una sola cita: un día, una hora, un lugar, una audiencia y un QR, y asignar un grupo de
-- educadores metía a todos en esa cita. Ahora:
--   · `workshops` es el taller: qué se da, a qué pertenece y su plazo (`fecha_inicio`–`fecha_fin`; un solo día es una
--     fecha fija). Puede encargarse a un grupo de educadores (`educador_grupo_id`). Su hora, lugar, espacio, audiencia y
--     asistentes esperados, si los tiene, son lo fijado para todas sus asignaciones;
--   · `workshop_educadores` pasa a ser `workshop_asignaciones`: cada una es un solo educador con su fecha, su hora, su
--     lugar, su espacio, su audiencia y sus esperados. Un educador puede tener varias en el mismo taller;
--   · la conexión (el QR) y el cierre cuelgan de la asignación; el historial anota también la asignación.
-- Un taller encargado a un grupo da una asignación a cada miembro activo, que la agenda en Educators dentro del plazo.
-- Nadie tiene dos asignaciones que se crucen en hora.
--
-- Lo que ya hay pasa sin perder nada: cada taller toma su fecha como plazo de un día, cada educador asignado pasa a
-- ser una asignación con la fecha, la hora, el lugar y la audiencia del taller, y las conexiones y los cierres se
-- mueven a su asignación.

-- Los triggers de usuario no corren mientras se mueven los datos (un archivado no se toca, por ejemplo); se
-- vuelven a activar al final.
alter table workshops disable trigger user;
alter table workshop_educadores disable trigger user;
alter table workshop_conexiones disable trigger user;
alter table workshop_feedback disable trigger user;

-- ═════════════════════════════════════════════════════════════════════════════
-- EL TALLER: su plazo y su grupo
-- ═════════════════════════════════════════════════════════════════════════════
alter table workshops rename column fecha to fecha_inicio;
alter table workshops add column fecha_fin date;
update workshops set fecha_fin = fecha_inicio;
alter table workshops add constraint workshops_plazo check (
  (fecha_inicio is null) = (fecha_fin is null) and (fecha_fin is null or fecha_fin >= fecha_inicio));
alter index workshops_organizacion_id_fecha_idx rename to workshops_organizacion_id_fecha_inicio_idx;
alter index workshops_estado_fecha_idx rename to workshops_estado_fecha_inicio_idx;

-- Para quién se encarga: un grupo de educadores (opcional). Si el grupo se borra, el taller sigue con sus asignaciones.
alter table workshops add column educador_grupo_id bigint;
alter table workshops add constraint workshops_educador_grupo_id_organizacion_id_fkey
  foreign key (educador_grupo_id, organizacion_id) references educador_grupos (id, organizacion_id)
  on delete set null (educador_grupo_id);
create index on workshops (educador_grupo_id);

-- ═════════════════════════════════════════════════════════════════════════════
-- LAS ASIGNACIONES: un educador, su lugar y su horario
-- ═════════════════════════════════════════════════════════════════════════════
alter table workshop_educadores rename to workshop_asignaciones;
alter sequence workshop_educadores_id_seq rename to workshop_asignaciones_id_seq;
alter table workshop_asignaciones rename constraint workshop_educadores_pkey to workshop_asignaciones_pkey;
alter table workshop_asignaciones rename constraint workshop_educadores_check to workshop_asignaciones_terminado_check;
alter table workshop_asignaciones rename constraint workshop_educadores_dispositivos_unidos_check to workshop_asignaciones_dispositivos_unidos_check;
alter table workshop_asignaciones rename constraint workshop_educadores_educador_id_fkey to workshop_asignaciones_educador_id_fkey;
alter table workshop_asignaciones rename constraint workshop_educadores_educador_id_organizacion_id_fkey to workshop_asignaciones_educador_id_organizacion_id_fkey;
alter table workshop_asignaciones rename constraint workshop_educadores_workshop_id_organizacion_id_fkey to workshop_asignaciones_workshop_id_organizacion_id_fkey;
alter index workshop_educadores_educador_id_idx rename to workshop_asignaciones_educador_id_idx;
alter index workshop_educadores_organizacion_id_idx rename to workshop_asignaciones_organizacion_id_idx;
alter policy workshop_educadores_acceso on workshop_asignaciones rename to workshop_asignaciones_acceso;

-- Un educador puede tener varias en el mismo taller (pediatría: dos clínicas). El grupo ahora es del taller.
alter table workshop_asignaciones drop constraint workshop_educadores_workshop_id_educador_id_key;
alter table workshop_asignaciones drop column educador_grupo_id;

drop trigger workshop_educadores_organizacion on workshop_asignaciones;
drop trigger workshop_educadores_valida on workshop_asignaciones;
drop trigger workshop_educadores_baja on workshop_asignaciones;
drop trigger workshop_educadores_finaliza on workshop_asignaciones;
drop function workshop_educadores_valida();
drop function workshop_educadores_baja();

alter table workshop_asignaciones
  add column fecha                date,
  add column hora_inicio          time,
  add column hora_fin             time,
  add column lugar_id             bigint,
  add column espacio              text,      -- dónde dentro del lugar («Aula 3A», «Salón de clase»)
  add column grupo_audiencia_id   bigint,
  add column asistentes_estimados int check (asistentes_estimados >= 0),
  add constraint workshop_asignaciones_id_organizacion_id_key unique (id, organizacion_id),
  add constraint workshop_asignaciones_horas check (hora_fin is null or hora_inicio is null or hora_fin > hora_inicio),
  add constraint workshop_asignaciones_lugar_id_organizacion_id_fkey
    foreign key (lugar_id, organizacion_id) references lugares (id, organizacion_id),
  add constraint workshop_asignaciones_grupo_audiencia_id_organizacion_id_fkey
    foreign key (grupo_audiencia_id, organizacion_id) references grupos_audiencia (id, organizacion_id);

update workshop_asignaciones a
   set fecha = w.fecha_inicio, hora_inicio = w.hora_inicio, hora_fin = w.hora_fin, lugar_id = w.lugar_id,
       espacio = w.espacio, grupo_audiencia_id = w.grupo_audiencia_id, asistentes_estimados = w.asistentes_estimados
  from workshops w
 where w.id = a.workshop_id;

create index on workshop_asignaciones (workshop_id);
create index on workshop_asignaciones (organizacion_id, fecha);
create index on workshop_asignaciones (educador_id, fecha);
create index on workshop_asignaciones (lugar_id);
create index on workshop_asignaciones (grupo_audiencia_id);

-- ═════════════════════════════════════════════════════════════════════════════
-- EL CIERRE, LA CONEXIÓN Y EL HISTORIAL, DE LA ASIGNACIÓN
-- ═════════════════════════════════════════════════════════════════════════════
alter table workshop_feedback rename column workshop_educador_id to workshop_asignacion_id;
alter table workshop_feedback rename constraint workshop_feedback_workshop_educador_id_fkey to workshop_feedback_workshop_asignacion_id_fkey;
alter table workshop_feedback rename constraint workshop_feedback_workshop_educador_id_key to workshop_feedback_workshop_asignacion_id_key;

-- Cada asignación abre su conexión (su QR). La que ya había pasa a la asignación que empezó el taller.
drop policy workshop_conexiones_lectura on workshop_conexiones;
alter table workshop_conexiones add column workshop_asignacion_id bigint;
update workshop_conexiones c
   set workshop_asignacion_id = (select a.id from workshop_asignaciones a where a.workshop_id = c.workshop_id
                                  order by a.iniciado_en nulls last, a.id limit 1);
delete from workshop_conexiones where workshop_asignacion_id is null;
alter table workshop_conexiones alter column workshop_asignacion_id set not null;
drop index workshop_conexiones_una_abierta;
alter table workshop_conexiones drop column workshop_id;
alter table workshop_conexiones add constraint workshop_conexiones_workshop_asignacion_id_organizacion_id_fkey
  foreign key (workshop_asignacion_id, organizacion_id) references workshop_asignaciones (id, organizacion_id) on delete cascade;
create index on workshop_conexiones (workshop_asignacion_id);
create unique index workshop_conexiones_una_abierta on workshop_conexiones (workshop_asignacion_id) where cerrada_en is null;
create policy workshop_conexiones_lectura on workshop_conexiones for select to authenticated
  using (workshop_asignacion_id in (select id from workshop_asignaciones));

-- El historial del taller y, si el cambio es de una sola asignación (moverla, cancelarla), cuál.
alter table workshop_historial add column workshop_asignacion_id bigint references workshop_asignaciones (id) on delete cascade;
create index on workshop_historial (workshop_asignacion_id);

-- ═════════════════════════════════════════════════════════════════════════════
-- REGLAS DEL TALLER
-- ═════════════════════════════════════════════════════════════════════════════
-- Alguna de sus asignaciones ya se empezó.
create or replace function workshop_empezado(p_workshop_id bigint)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from workshop_asignaciones where workshop_id = p_workshop_id and iniciado_en is not null)
$$;

-- Qué se programa (storyboard disponible y en su idioma) y, dentro de una jornada, que su plazo cae en sus días.
create or replace function workshops_valida()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_sb storyboards;
  v_j  jornadas;
begin
  if tg_op = 'UPDATE' and new.storyboard_id = old.storyboard_id and new.idioma_contenido = old.idioma_contenido
     and new.organizacion_id = old.organizacion_id and new.jornada_id is not distinct from old.jornada_id
     and new.fecha_inicio is not distinct from old.fecha_inicio and new.fecha_fin is not distinct from old.fecha_fin
     and not (new.estado = 'PUBLICADO' and old.estado is distinct from 'PUBLICADO') then
    return new;
  end if;

  select * into v_sb from storyboards where id = new.storyboard_id;

  if not disponible_para_organizacion(new.storyboard_id, new.organizacion_id) then
    if v_sb.estado_publicacion <> 'PUBLICADO' then
      raise exception 'El storyboard % no está publicado', new.storyboard_id;
    elsif v_sb.organizacion_id is not null then
      raise exception 'El storyboard % es personalizado de otra organización', new.storyboard_id;
    end if;
    raise exception 'El storyboard % no está disponible en los países de la organización', new.storyboard_id;
  end if;
  if not new.idioma_contenido = any (v_sb.idiomas) then
    raise exception 'El storyboard % no está en el idioma %', new.storyboard_id, new.idioma_contenido;
  end if;

  if new.jornada_id is not null then
    select * into v_j from jornadas where id = new.jornada_id;
    if v_j.organizacion_id is distinct from new.organizacion_id then
      raise exception 'La jornada % es de otra organización', new.jornada_id;
    end if;
    if new.fecha_inicio is not null and (new.fecha_inicio < v_j.fecha_inicio or new.fecha_fin > v_j.fecha_fin) then
      if new.fecha_inicio = new.fecha_fin then
        raise exception 'La fecha % está fuera de la jornada «%» (% a %)', new.fecha_inicio, v_j.nombre, v_j.fecha_inicio, v_j.fecha_fin;
      end if;
      raise exception 'Del % al % está fuera de la jornada «%» (% a %)', new.fecha_inicio, new.fecha_fin, v_j.nombre,
        v_j.fecha_inicio, v_j.fecha_fin;
    end if;
  end if;
  return new;
end;
$$;

-- Un lugar o una audiencia retirados no entran en un taller nuevo; el taller de un programa cae en sus fechas.
create or replace function workshops_valida_lugar_grupo_programa()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_p programas;
begin
  if new.lugar_id is not null and (tg_op = 'INSERT' or new.lugar_id is distinct from old.lugar_id)
     and not (select activo from lugares where id = new.lugar_id) then
    raise exception 'El lugar está retirado: elige otro o vuelve a activarlo';
  end if;
  if new.grupo_audiencia_id is not null
     and (tg_op = 'INSERT' or new.grupo_audiencia_id is distinct from old.grupo_audiencia_id)
     and not (select activo from grupos_audiencia where id = new.grupo_audiencia_id) then
    raise exception 'El grupo está retirado: elige otro o vuelve a activarlo';
  end if;
  if new.programa_id is not null and new.fecha_inicio is not null and new.estado <> 'ARCHIVADO' then
    select * into v_p from programas where id = new.programa_id;
    if new.fecha_inicio < v_p.fecha_inicio or new.fecha_fin > v_p.fecha_fin then
      if new.fecha_inicio = new.fecha_fin then
        raise exception 'La fecha % está fuera del programa «%» (% a %)', new.fecha_inicio, v_p.nombre, v_p.fecha_inicio, v_p.fecha_fin;
      end if;
      raise exception 'Del % al % está fuera del programa «%» (% a %)', new.fecha_inicio, new.fecha_fin, v_p.nombre,
        v_p.fecha_inicio, v_p.fecha_fin;
    end if;
  end if;
  return new;
end;
$$;

-- El ciclo del taller, para cualquier camino (Admin, Educators o SQL):
--   · nace en borrador o en revisión; se publica con su fecha (o su plazo) y al menos una asignación. Las que no
--     tienen todavía fecha, hora, lugar o audiencia las agenda su educador antes de empezar;
--   · publicado no vuelve atrás: se finaliza o se cancela (si nadie lo empezó);
--   · reprogramar = de finalizado o cancelado a publicado, desde hoy, si nadie lo empezó;
--   · archivado (descartado) no se modifica.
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

  -- Un archivado no se toca, salvo para soltarlo de su jornada o de su grupo cuando se borran (`on delete set null`).
  if old.estado = 'ARCHIVADO'
     and not ((new.jornada_id is null and old.jornada_id is not null
               and (to_jsonb(new) - 'jornada_id') = (to_jsonb(old) - 'jornada_id'))
           or (new.educador_grupo_id is null and old.educador_grupo_id is not null
               and (to_jsonb(new) - 'educador_grupo_id') = (to_jsonb(old) - 'educador_grupo_id'))) then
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

-- El historial del taller: cancelarlo, reprogramarlo y mover su fecha cuando está publicado.
create or replace function workshops_anota_historial()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_perfil bigint := (select id from perfiles where usuario_id = auth.uid());
begin
  if new.estado = 'CANCELADO' and old.estado <> 'CANCELADO' then
    insert into workshop_historial (tipo, fecha_anterior, motivo, workshop_id, perfil_id)
    values ('CANCELADO', old.fecha_inicio, new.motivo_cancelacion, new.id, v_perfil);
  elsif new.estado = 'PUBLICADO' and old.estado in ('FINALIZADO', 'CANCELADO') then
    insert into workshop_historial (tipo, fecha_anterior, fecha_nueva, workshop_id, perfil_id)
    values ('REPROGRAMADO', old.fecha_inicio, new.fecha_inicio, new.id, v_perfil);
  elsif new.estado = 'PUBLICADO' and old.estado = 'PUBLICADO' and new.fecha_inicio is distinct from old.fecha_inicio then
    insert into workshop_historial (tipo, fecha_anterior, fecha_nueva, workshop_id, perfil_id)
    values ('FECHA_CAMBIADA', old.fecha_inicio, new.fecha_inicio, new.id, v_perfil);
  end if;
  return null;
end;
$$;

-- Lo fijado en el taller pasa a sus asignaciones que aún no empezaron (el trigger de ellas lo copia al tocarlas).
-- Lo que ya se dio no cambia: si una asignación dada quedaría fuera del plazo nuevo, no se cambia el plazo.
create function workshops_propaga()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if new.estado = 'ARCHIVADO' then
    return null;
  end if;
  if new.fecha_inicio is not null and exists (
       select 1 from workshop_asignaciones a
        where a.workshop_id = new.id and a.iniciado_en is not null and a.fecha is not null
          and a.fecha not between new.fecha_inicio and new.fecha_fin) then
    raise exception 'El taller ya se dio en una fecha fuera de esas: no se cambia su plazo';
  end if;
  update workshop_asignaciones set fecha = fecha
   where workshop_id = new.id and iniciado_en is null;
  return null;
end;
$$;

create trigger workshops_propaga
  after update of fecha_inicio, fecha_fin, hora_inicio, hora_fin, lugar_id, espacio, grupo_audiencia_id, asistentes_estimados
  on workshops
  for each row execute function workshops_propaga();

-- Un taller encargado a un grupo da una asignación a cada miembro activo que aún no tiene una, mientras el taller está
-- por darse. Si se cambia por otro grupo, salen las asignaciones sin empezar de quien estaba en el anterior y no en el
-- nuevo. Si se queda sin grupo (se quitó o se borró el grupo), las asignaciones se quedan: el taller sigue igual.
create function workshops_sincroniza_grupo()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if new.estado not in ('BORRADOR', 'EN_REVISION', 'PUBLICADO') then
    return null;
  end if;
  if tg_op = 'UPDATE' and old.educador_grupo_id is not null and new.educador_grupo_id is not null
     and old.educador_grupo_id <> new.educador_grupo_id then
    delete from workshop_asignaciones a
     where a.workshop_id = new.id and a.iniciado_en is null
       and exists (select 1 from educador_grupo_miembros m
                    where m.educador_grupo_id = old.educador_grupo_id and m.educador_id = a.educador_id)
       and not exists (select 1 from educador_grupo_miembros m
                        where m.educador_grupo_id = new.educador_grupo_id and m.educador_id = a.educador_id);
  end if;
  if new.educador_grupo_id is not null then
    insert into workshop_asignaciones (workshop_id, educador_id, organizacion_id)
    select new.id, m.educador_id, new.organizacion_id
      from educador_grupo_miembros m
      join educadores e on e.id = m.educador_id
     where m.educador_grupo_id = new.educador_grupo_id and e.activo and e.deleted_at is null
       and not exists (select 1 from workshop_asignaciones a where a.workshop_id = new.id and a.educador_id = m.educador_id)
     order by m.educador_id;
  end if;
  return null;
end;
$$;

create trigger workshops_sincroniza_grupo
  after insert or update of educador_grupo_id, estado on workshops
  for each row execute function workshops_sincroniza_grupo();

-- Cierra la conexión abierta de una asignación: el código deja de valer y el tiempo de quien seguía conectado se suma.
create function asignacion_cierra_conexion(p_asignacion_id bigint)
returns void
language sql
security definer set search_path = public
as $$
  with cerrada as (
    update workshop_conexiones set cerrada_en = now()
     where workshop_asignacion_id = p_asignacion_id and cerrada_en is null
    returning id
  )
  update workshop_conexion_participantes p
     set segundos_conectado = p.segundos_conectado + greatest(0, extract(epoch from now() - p.conectado_desde))::int,
         conectado_desde = null,
         ultima_salida_en = now()
    from cerrada
   where p.workshop_conexion_id = cerrada.id and p.conectado_desde is not null;
$$;

-- Un taller que deja de estar publicado cierra las conexiones de todas sus asignaciones.
create or replace function workshops_cierra_conexion()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  perform asignacion_cierra_conexion(a.id) from workshop_asignaciones a where a.workshop_id = new.id;
  return null;
end;
$$;

drop function workshop_cierra_conexion(bigint);

-- Pasa a FINALIZADO lo publicado cuyo plazo ya pasó (la tarea de cada hora, 0009). Margen de 12 h sobre UTC.
create or replace function finalizar_workshops_vencidos()
returns int
language plpgsql
security definer set search_path = public
as $$
declare
  v_n int;
begin
  update workshops set estado = 'FINALIZADO'
   where estado = 'PUBLICADO' and fecha_fin < (now() - interval '12 hours')::date;
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- REGLAS DE LAS ASIGNACIONES
-- ═════════════════════════════════════════════════════════════════════════════
-- Toma lo que el taller fija para todas: un plazo de un solo día es su fecha, y su hora, su lugar, su espacio, su
-- audiencia y sus esperados, si los tiene. Sin hora de fin, la de la duración del storyboard. Lo que ya se dio no
-- cambia. Corre después de fijar la organización y antes de validar (los BEFORE van por orden alfabético).
create function workshop_asignaciones_toma_del_taller()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_w   workshops;
  v_min int;
  v_fin time;
begin
  if tg_op = 'UPDATE' and old.iniciado_en is not null then
    return new;
  end if;
  select * into v_w from workshops where id = new.workshop_id;
  if v_w.fecha_inicio is not null and v_w.fecha_inicio = v_w.fecha_fin then
    new.fecha := v_w.fecha_inicio;
  end if;
  if v_w.hora_inicio is not null then
    new.hora_inicio := v_w.hora_inicio;
    new.hora_fin := v_w.hora_fin;
  end if;
  if v_w.lugar_id is not null then
    new.lugar_id := v_w.lugar_id;
  end if;
  if nullif(btrim(v_w.espacio), '') is not null then
    new.espacio := v_w.espacio;
  end if;
  if v_w.grupo_audiencia_id is not null then
    new.grupo_audiencia_id := v_w.grupo_audiencia_id;
  end if;
  if v_w.asistentes_estimados is not null then
    new.asistentes_estimados := v_w.asistentes_estimados;
  end if;
  if new.hora_inicio is not null and new.hora_fin is null then
    select duracion_min into v_min from storyboards where id = v_w.storyboard_id;
    v_fin := new.hora_inicio + make_interval(mins => coalesce(v_min, 30));
    new.hora_fin := case when v_fin > new.hora_inicio then v_fin else '23:59'::time end;
  end if;
  return new;
end;
$$;

-- Se asigna a un educador activo; lo que ya se empezó no cambia de fecha, hora, lugar ni audiencia; solo se empieza
-- una asignación agendada de un taller publicado; su fecha cae en el plazo del taller; el lugar y la audiencia que se
-- eligen están activos; y nadie tiene dos asignaciones que se crucen en hora (las canceladas y las de talleres
-- cancelados o archivados no cuentan).
create function workshop_asignaciones_valida()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_w      workshops;
  v_otra   record;
  v_nombre text;
begin
  if (tg_op = 'INSERT' or new.educador_id <> old.educador_id) and not exists (
       select 1 from educadores where id = new.educador_id and activo and deleted_at is null) then
    raise exception 'El educador % no está activo', new.educador_id;
  end if;
  select * into v_w from workshops where id = new.workshop_id;

  if tg_op = 'UPDATE' and old.iniciado_en is not null
     and (new.fecha, new.hora_inicio, new.hora_fin, new.lugar_id, new.espacio, new.grupo_audiencia_id)
         is distinct from (old.fecha, old.hora_inicio, old.hora_fin, old.lugar_id, old.espacio, old.grupo_audiencia_id) then
    raise exception 'Ese taller ya se empezó: no cambia de fecha, hora, lugar ni audiencia';
  end if;
  if new.iniciado_en is not null and (tg_op = 'INSERT' or old.iniciado_en is null) then
    if v_w.estado <> 'PUBLICADO' then
      raise exception 'Solo se empieza un workshop publicado';
    end if;
    if new.fecha is null or new.hora_inicio is null or new.lugar_id is null or new.grupo_audiencia_id is null then
      raise exception 'Antes de empezar, agenda la fecha, la hora, el lugar y la audiencia';
    end if;
  end if;
  if new.fecha is not null and v_w.fecha_inicio is not null and new.fecha not between v_w.fecha_inicio and v_w.fecha_fin then
    raise exception 'La fecha % está fuera del plazo del taller (% a %)', new.fecha, v_w.fecha_inicio, v_w.fecha_fin;
  end if;
  if new.lugar_id is not null and (tg_op = 'INSERT' or new.lugar_id is distinct from old.lugar_id)
     and not (select activo from lugares where id = new.lugar_id) then
    raise exception 'El lugar está retirado: elige otro o vuelve a activarlo';
  end if;
  if new.grupo_audiencia_id is not null
     and (tg_op = 'INSERT' or new.grupo_audiencia_id is distinct from old.grupo_audiencia_id)
     and not (select activo from grupos_audiencia where id = new.grupo_audiencia_id) then
    raise exception 'El grupo está retirado: elige otro o vuelve a activarlo';
  end if;

  if new.estado <> 'CANCELADO' and new.fecha is not null and new.hora_inicio is not null
     and v_w.estado not in ('CANCELADO', 'ARCHIVADO') then
    select a.hora_inicio, a.hora_fin into v_otra
      from workshop_asignaciones a
      join workshops w on w.id = a.workshop_id
     where a.educador_id = new.educador_id and a.id <> new.id and a.estado <> 'CANCELADO'
       and w.estado not in ('CANCELADO', 'ARCHIVADO')
       and a.fecha = new.fecha and a.hora_inicio is not null
       and a.hora_inicio < coalesce(new.hora_fin, new.hora_inicio + interval '1 minute')
       and new.hora_inicio < coalesce(a.hora_fin, a.hora_inicio + interval '1 minute')
     order by a.hora_inicio
     limit 1;
    if found then
      select concat_ws(' ', nombre, apellido) into v_nombre from educadores where id = new.educador_id;
      raise exception '% ya tiene otro taller el % de % a %', v_nombre, to_char(new.fecha, 'DD/MM/YYYY'),
        to_char(v_otra.hora_inicio, 'HH24:MI'), coalesce(to_char(v_otra.hora_fin, 'HH24:MI'), '?');
    end if;
  end if;
  return new;
end;
$$;

-- Un taller publicado conserva al menos una asignación: para cambiar de educador, se asigna el nuevo antes de quitar
-- al anterior. Si lo que se borra es el taller (cascada), ya no está y no aplica.
create function workshop_asignaciones_baja()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if (select estado from workshops where id = old.workshop_id) = 'PUBLICADO'
     and not exists (select 1 from workshop_asignaciones
                      where workshop_id = old.workshop_id and id <> old.id and estado <> 'CANCELADO') then
    raise exception 'Un workshop publicado necesita al menos un educador: asigna otro antes de quitar este';
  end if;
  return old;
end;
$$;

-- El historial de una sola asignación de un taller publicado: cancelarla y, en un taller con plazo de varios días,
-- moverla a otra fecha (en uno de un día, lo anota el taller).
create function workshop_asignaciones_historial()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_w      workshops;
  v_perfil bigint := (select id from perfiles where usuario_id = auth.uid());
begin
  select * into v_w from workshops where id = new.workshop_id;
  if v_w.estado is distinct from 'PUBLICADO' then
    return null;
  end if;
  if new.estado = 'CANCELADO' and old.estado <> 'CANCELADO' then
    insert into workshop_historial (tipo, fecha_anterior, workshop_id, workshop_asignacion_id, perfil_id)
    values ('CANCELADO', old.fecha, new.workshop_id, new.id, v_perfil);
  elsif old.fecha is not null and new.fecha is distinct from old.fecha and v_w.fecha_inicio <> v_w.fecha_fin then
    insert into workshop_historial (tipo, fecha_anterior, fecha_nueva, workshop_id, workshop_asignacion_id, perfil_id)
    values ('FECHA_CAMBIADA', old.fecha, new.fecha, new.workshop_id, new.id, v_perfil);
  end if;
  return null;
end;
$$;

-- Al guardar el cierre, la asignación queda completada.
create or replace function workshop_feedback_completa()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  update workshop_asignaciones
     set estado = 'COMPLETADO',
         terminado_en = coalesce(terminado_en, now())
   where id = new.workshop_asignacion_id;
  return new;
end;
$$;

-- Cuando todas sus asignaciones están completadas (o canceladas), el taller pasa a FINALIZADO sin esperar a la tarea.
create or replace function workshop_finaliza_si_completo()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  if new.estado = 'COMPLETADO' and not exists (
       select 1 from workshop_asignaciones
        where workshop_id = new.workshop_id and estado not in ('COMPLETADO', 'CANCELADO')) then
    update workshops set estado = 'FINALIZADO' where id = new.workshop_id and estado = 'PUBLICADO';
  end if;
  return new;
end;
$$;

create trigger workshop_asignaciones_organizacion
  before insert or update on workshop_asignaciones
  for each row execute function fija_organizacion_del_workshop();
create trigger workshop_asignaciones_toma
  before insert or update on workshop_asignaciones
  for each row execute function workshop_asignaciones_toma_del_taller();
create trigger workshop_asignaciones_valida
  before insert or update on workshop_asignaciones
  for each row execute function workshop_asignaciones_valida();
create trigger workshop_asignaciones_baja
  before delete on workshop_asignaciones
  for each row execute function workshop_asignaciones_baja();
create trigger workshop_asignaciones_finaliza
  after update of estado on workshop_asignaciones
  for each row execute function workshop_finaliza_si_completo();
create trigger workshop_asignaciones_historial
  after update on workshop_asignaciones
  for each row execute function workshop_asignaciones_historial();

-- ═════════════════════════════════════════════════════════════════════════════
-- LOS GRUPOS EN VIVO
-- ═════════════════════════════════════════════════════════════════════════════
-- Quien entra a un grupo recibe su asignación en los talleres del grupo que están por darse; quien sale pierde las que
-- todavía no tiene agendadas (sin fecha, hora, lugar o audiencia), salvo que fuera la última de un taller publicado.
-- Si lo que se borra es el grupo entero (la cascada), los talleres no se tocan.
create function educador_grupo_miembros_asignaciones()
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
    select w.id, new.educador_id, w.organizacion_id
      from workshops w
      join educadores e on e.id = new.educador_id
     where w.educador_grupo_id = new.educador_grupo_id
       and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
       and (w.fecha_fin is null or w.fecha_fin >= current_date)
       and e.activo and e.deleted_at is null
       and not exists (select 1 from workshop_asignaciones a where a.workshop_id = w.id and a.educador_id = new.educador_id);
    return null;
  end if;

  delete from workshop_asignaciones a
   using workshops w
   where w.id = a.workshop_id and w.educador_grupo_id = old.educador_grupo_id
     and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
     and a.educador_id = old.educador_id and a.iniciado_en is null
     and (a.fecha is null or a.hora_inicio is null or a.lugar_id is null or a.grupo_audiencia_id is null)
     and exists (select 1 from workshop_asignaciones o
                  where o.workshop_id = a.workshop_id and o.id <> a.id and o.estado <> 'CANCELADO');
  return null;
end;
$$;

create trigger educador_grupo_miembros_asignaciones
  after insert or delete on educador_grupo_miembros
  for each row execute function educador_grupo_miembros_asignaciones();

-- ═════════════════════════════════════════════════════════════════════════════
-- JORNADAS, PROGRAMAS Y STORYBOARDS: con el plazo
-- ═════════════════════════════════════════════════════════════════════════════
-- Una jornada no cambia de días si deja fuera a alguno de sus talleres (los archivados no cuentan).
create or replace function jornadas_valida_fechas()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_fecha date;
  v_n     int;
begin
  select w.fecha_inicio, count(*) over () into v_fecha, v_n
    from workshops w
   where w.jornada_id = new.id and w.fecha_inicio is not null and w.estado <> 'ARCHIVADO'
     and (w.fecha_inicio < new.fecha_inicio or w.fecha_fin > new.fecha_fin)
   order by w.fecha_inicio
   limit 1;
  if v_fecha is not null then
    raise exception 'La jornada «%» tiene % workshop(s) fuera de esas fechas (el primero, el %): muévelos o sácalos antes',
      new.nombre, v_n, v_fecha;
  end if;
  return new;
end;
$$;

-- Un programa no cambia de fechas si deja fuera a alguno de sus talleres.
create or replace function programas_valida_fechas()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_fecha date;
begin
  select min(w.fecha_inicio) into v_fecha
    from workshops w
   where w.programa_id = new.id and w.fecha_inicio is not null and w.estado <> 'ARCHIVADO'
     and (w.fecha_inicio < new.fecha_inicio or w.fecha_fin > new.fecha_fin);
  if v_fecha is not null then
    raise exception 'El programa «%» tiene talleres fuera de esas fechas (el primero, el %): muévelos antes', new.nombre, v_fecha;
  end if;
  return new;
end;
$$;

-- La publicación de un storyboard, con los talleres por venir según su plazo.
create or replace function storyboards_valida_publicacion()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_pais   text;
  v_org    text;
  v_idioma idioma;
  v_n      int;
begin
  select p into v_pais from unnest(new.paises_disponibles) p
   where not exists (select 1 from paises x where x.codigo = p and x.activo) limit 1;
  if v_pais is not null then
    raise exception 'El país % no está en el catálogo de países', v_pais;
  end if;
  if new.estado_publicacion = 'PUBLICADO' and cardinality(new.paises_disponibles) = 0 then
    raise exception 'Para publicar «%» elige al menos un país', new.slug;
  end if;
  if new.publicado_hogar and (new.estado_publicacion <> 'PUBLICADO' or new.organizacion_id is not null) then
    if tg_op = 'UPDATE' and old.publicado_hogar then
      new.publicado_hogar := false;   -- se archivó, se despublicó o pasó a personalizado: sale del hogar
    elsif new.organizacion_id is not null then
      raise exception '«%» es personalizado: en el hogar solo sale el contenido de Nutrinación', new.slug;
    else
      raise exception 'Para que «%» salga en el hogar, primero publícalo', new.slug;
    end if;
  end if;
  if tg_op = 'INSERT' then
    return new;
  end if;

  if new.estado_publicacion in ('REGISTRADO', 'EN_REVISION') and old.estado_publicacion in ('PUBLICADO', 'ARCHIVADO')
     and exists (select 1 from workshops where storyboard_id = new.id) then
    raise exception '«%» ya se usa en workshops: archívalo en lugar de despublicarlo', new.slug;
  end if;

  if new.organizacion_id is distinct from old.organizacion_id and exists (select 1 from workshops where storyboard_id = new.id) then
    raise exception '«%» ya tiene workshops: no puede cambiar de organización', new.slug;
  end if;

  -- Un estándar sigue disponible para cada organización que lo tiene programado: comparten país.
  if new.organizacion_id is null then
    select o.nombre, count(*) over () into v_org, v_n
      from workshops w join organizaciones o on o.id = w.organizacion_id
     where w.storyboard_id = new.id and w.estado = 'PUBLICADO' and w.fecha_fin >= current_date
       and not (new.paises_disponibles && o.paises)
     limit 1;
    if v_org is not null then
      raise exception 'No se puede dejar fuera a «%»: tiene % workshop(s) publicado(s) por venir con este storyboard', v_org, v_n;
    end if;
  end if;

  foreach v_idioma in array old.idiomas loop
    continue when v_idioma = any (new.idiomas);
    select count(*) into v_n from workshops
     where storyboard_id = new.id and idioma_contenido = v_idioma and estado = 'PUBLICADO' and fecha_fin >= current_date;
    if v_n > 0 then
      raise exception 'No se puede quitar el idioma «%»: hay % workshop(s) publicado(s) en ese idioma por venir', v_idioma, v_n;
    end if;
  end loop;

  return new;
end;
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- EDUCADORES: historial, baja y Platform
-- ═════════════════════════════════════════════════════════════════════════════
create or replace function educador_tiene_historial(p_educador_id bigint)
returns boolean
language plpgsql
stable security definer set search_path = public
as $$
declare
  v_org bigint;
begin
  select organizacion_id into v_org from educadores where id = p_educador_id and deleted_at is null;
  if v_org is null or v_org not in (select organizaciones_opero()) then
    raise exception 'Sin permiso sobre el educador %', p_educador_id using errcode = '42501';
  end if;

  return exists (
    select 1
      from workshop_asignaciones a
      join workshops w on w.id = a.workshop_id
     where a.educador_id = p_educador_id
       and (a.iniciado_en is not null
            or a.terminado_en is not null
            or a.estado in ('EN_CURSO', 'COMPLETADO')
            or exists (select 1 from workshop_feedback f where f.workshop_asignacion_id = a.id)
            or (w.estado = 'FINALIZADO' and a.estado <> 'CANCELADO')));
end;
$$;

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
    -- Sale de sus grupos y de lo que no ha empezado en los talleres encargados a un grupo: esas asignaciones eran
    -- suyas por estar en el grupo.
    delete from educador_grupo_miembros where educador_id = new.id;
    delete from workshop_asignaciones a
     using workshops w
     where w.id = a.workshop_id and w.educador_grupo_id is not null
       and w.estado in ('BORRADOR', 'EN_REVISION', 'PUBLICADO')
       and a.educador_id = new.id and a.iniciado_en is null;
  end if;
  return new;
end;
$$;

create or replace function platform_uso(p_organizacion_id bigint default null)
returns table (organizacion_id bigint, educadores int, personalizados int, talleres int, jornadas int,
               educadores_sin_acceso int, talleres_proximos int, ultima_actividad timestamptz)
language plpgsql
stable security definer set search_path = public
as $$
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
         (select count(*)::int from workshops w where w.organizacion_id = o.id and w.estado = 'PUBLICADO' and w.fecha_fin >= current_date),
         (select max(x) from (
            select max(w.created_at) as x from workshops w where w.organizacion_id = o.id
            union all
            select max(a.iniciado_en) from workshop_asignaciones a where a.organizacion_id = o.id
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
-- EDUCATORS: todo va por la asignación
-- ═════════════════════════════════════════════════════════════════════════════
drop function educador_asignacion(bigint[], bigint, text);
drop function educador_guia(bigint);
drop function educador_iniciar(bigint);
drop function educador_terminar(bigint);
drop function educador_guardar_feedback(bigint, jsonb);

-- La asignación de uno de los educadores de la sesión, si está a su alcance para lo que pide: verla (publicada,
-- finalizada o cancelada), agendarla o empezarla (publicada) o dejar su cierre (publicada o finalizada).
create function educador_asignacion(p_ids bigint[], p_asignacion_id bigint, p_para text)
returns workshop_asignaciones
language plpgsql stable security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones;
  v_estados    estado_workshop[] := case p_para
                                      when 'iniciar' then '{PUBLICADO}'
                                      when 'agendar' then '{PUBLICADO}'
                                      when 'feedback' then '{PUBLICADO,FINALIZADO}'
                                      else '{PUBLICADO,FINALIZADO,CANCELADO}'
                                    end::estado_workshop[];
begin
  select a.* into v_asignacion
    from workshop_asignaciones a
    join workshops w on w.id = a.workshop_id
   where a.id = p_asignacion_id
     and a.educador_id = any (p_ids)
     and a.estado <> 'CANCELADO'
     and w.publicado_en is not null
     and w.estado = any (v_estados);

  if v_asignacion.id is null then
    raise exception 'El taller % no está disponible para este educador', p_asignacion_id using errcode = '42501';
  end if;
  if p_para = 'agendar' and v_asignacion.iniciado_en is not null then
    raise exception 'Ese taller ya se empezó: no cambia de fecha, hora ni lugar';
  end if;
  return v_asignacion;
end;
$$;

-- Las asignaciones de los educadores de la sesión, de todas sus organizaciones: cada una es un taller que da, con lo
-- del taller (storyboard, plazo, jornada, grupo) y lo suyo (fecha, hora, lugar, audiencia, ejecución y cierre).
-- `porAgendar` dice si le falta fecha, hora, lugar o audiencia; `fijado`, lo que el taller fija y no se cambia.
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
               'grupoEducadores', g.nombre,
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
      left join educador_grupos g on g.id = w.educador_grupo_id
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

-- Agendar (o mover) su asignación mientras no la ha empezado: fecha dentro del plazo, hora, lugar, espacio, audiencia
-- y esperados. Lo que el taller fija lo vuelve a poner el trigger, así que solo cambia lo que el taller deja libre.
-- Las reglas (plazo, cruces, lugar y audiencia activos, de su organización) son las de la tabla.
create function educador_agendar(p_asignacion_id bigint, p_datos jsonb)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'agendar');
begin
  update workshop_asignaciones
     set fecha = nullif(p_datos->>'fecha', '')::date,
         hora_inicio = nullif(p_datos->>'horaInicio', '')::time,
         hora_fin = null,
         lugar_id = nullif(p_datos->>'lugarId', '')::bigint,
         espacio = nullif(left(btrim(coalesce(p_datos->>'espacio', '')), 120), ''),
         grupo_audiencia_id = nullif(p_datos->>'audienciaId', '')::bigint,
         asistentes_estimados = nullif(p_datos->>'asistentesEstimados', '')::int
   where id = v_asignacion.id;
end;
$$;

-- Otra asignación suya en un taller de su grupo (pediatría: el mismo taller en dos clínicas). Nace por agendar.
create function educador_agendar_otra(p_asignacion_id bigint)
returns bigint
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'iniciar');
  v_w          workshops;
  v_id         bigint;
begin
  select * into v_w from workshops where id = v_asignacion.workshop_id;
  if v_w.educador_grupo_id is null then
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

-- Quitar una asignación suya sin empezar, si tiene otra en el mismo taller. La única no la quita él: avisa a quien
-- organiza el taller.
create function educador_quitar_asignacion(p_asignacion_id bigint)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'agendar');
begin
  if not exists (select 1 from workshop_asignaciones
                  where workshop_id = v_asignacion.workshop_id and educador_id = v_asignacion.educador_id
                    and id <> v_asignacion.id and estado <> 'CANCELADO') then
    raise exception 'Es tu única asignación en este taller: si no puedes darlo, avisa a quien lo organiza';
  end if;
  delete from workshop_asignaciones where id = v_asignacion.id;
end;
$$;

-- Los lugares y las audiencias activos de la organización del taller, para agendar, y el último lugar donde dio un
-- taller en esa organización (sale primero).
create function educador_lugares_y_audiencias(p_asignacion_id bigint)
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'ver');
begin
  return jsonb_build_object(
    'lugares', coalesce((
      select jsonb_agg(jsonb_build_object('id', l.id, 'nombre', l.nombre, 'comunidad', c.nombre) order by l.nombre)
        from lugares l left join comunidades c on c.id = l.comunidad_id
       where l.organizacion_id = v_asignacion.organizacion_id and l.activo), '[]'::jsonb),
    'audiencias', coalesce((
      select jsonb_agg(jsonb_build_object('id', g.id, 'nombre', g.nombre, 'abierto', g.abierto)
                       order by g.publico_general desc, g.nombre)
        from grupos_audiencia g
       where g.organizacion_id = v_asignacion.organizacion_id and g.activo), '[]'::jsonb),
    'ultimoLugarId', (
      select a.lugar_id from workshop_asignaciones a
       where a.educador_id = v_asignacion.educador_id and a.organizacion_id = v_asignacion.organizacion_id
         and a.lugar_id is not null and a.id <> v_asignacion.id
       order by a.fecha desc nulls last, a.id desc
       limit 1));
end;
$$;

-- La guía en el idioma del taller (con el orden y el título de cada escena, 0015).
create function educador_guia(p_asignacion_id bigint)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'ver');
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

-- Empezar: la asignación pasa a en curso y abre su conexión (o toma la abierta, con una llave nueva).
create function educador_iniciar(p_asignacion_id bigint)
returns jsonb
language plpgsql security definer set search_path = public, extensions
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'iniciar');
  v_llave      text := encode(gen_random_bytes(24), 'hex');
  v_codigo     text;
begin
  update workshop_asignaciones
     set iniciado_en = coalesce(iniciado_en, now()),
         estado = case when estado = 'PENDIENTE' then 'EN_CURSO'::estado_asignacion else estado end
   where id = v_asignacion.id;

  update workshop_conexiones set llave_hash = encode(digest(v_llave, 'sha256'), 'hex')
   where workshop_asignacion_id = v_asignacion.id and cerrada_en is null
  returning codigo into v_codigo;

  while v_codigo is null loop
    begin
      insert into workshop_conexiones (codigo, llave_hash, workshop_asignacion_id, organizacion_id)
      values (conexion_codigo_nuevo(), encode(digest(v_llave, 'sha256'), 'hex'), v_asignacion.id, v_asignacion.organizacion_id)
      returning codigo into v_codigo;
    exception when unique_violation then
      -- Ese código ya lo tiene otro taller en curso, o esta conexión se abrió a la vez en otra
      -- pantalla: se toma la abierta o se prueba otro código.
      update workshop_conexiones set llave_hash = encode(digest(v_llave, 'sha256'), 'hex')
       where workshop_asignacion_id = v_asignacion.id and cerrada_en is null
      returning codigo into v_codigo;
    end;
  end loop;

  return jsonb_build_object('codigo', v_codigo, 'llave', v_llave);
end;
$$;

-- Terminar: cuenta los dispositivos conectados según su pantalla, cierra su conexión y anota el fin.
create function educador_terminar(p_asignacion_id bigint)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'feedback');
  v_unidos     int;
begin
  -- Los dispositivos conectados al terminar, según la pantalla del educador (Luis, 2026-11-26). Se cuentan antes de
  -- cerrar la conexión, que les cierra el tiempo.
  select count(*) filter (where p.estado = 'APROBADO' and p.conectado_desde is not null) into v_unidos
    from workshop_conexion_participantes p
   where p.workshop_conexion_id = (select id from workshop_conexiones where workshop_asignacion_id = v_asignacion.id
                                    order by abierta_en desc, id desc limit 1);
  perform asignacion_cierra_conexion(v_asignacion.id);
  update workshop_asignaciones
     set iniciado_en = coalesce(iniciado_en, now()),
         terminado_en = now(),
         dispositivos_unidos = coalesce(nullif(v_unidos, 0), dispositivos_unidos)
   where id = v_asignacion.id;
end;
$$;

-- El cierre de su asignación (niñas y niños opcionales: con uno, el otro es el resto).
create function educador_guardar_feedback(p_asignacion_id bigint, p_feedback jsonb)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_asignacion workshop_asignaciones := educador_asignacion(educadores_de_sesion(), p_asignacion_id, 'feedback');
  v_feedback   workshop_feedback;
  v_total      int := (p_feedback->>'asistentes')::int;
  v_ninas      int := coalesce((p_feedback->>'ninas')::int, v_total - (p_feedback->>'ninos')::int);
  v_ninos      int := coalesce((p_feedback->>'ninos')::int, v_total - v_ninas);
begin
  insert into workshop_feedback (workshop_asignacion_id, calificacion, asistentes_reales, asistentes_ninas, asistentes_ninos,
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
  on conflict (workshop_asignacion_id) do update
     set calificacion = excluded.calificacion,
         asistentes_reales = excluded.asistentes_reales,
         asistentes_ninas = excluded.asistentes_ninas,
         asistentes_ninos = excluded.asistentes_ninos,
         participacion_grupo = excluded.participacion_grupo,
         claridad_contenido = excluded.claridad_contenido,
         dificultades_grupo = excluded.dificultades_grupo,
         material_faltante = excluded.material_faltante
  returning * into v_feedback;

  update workshop_asignaciones set dispositivos_unidos = (p_feedback->>'dispositivos')::int where id = v_asignacion.id;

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

-- El dispositivo busca el taller por el código de la conexión abierta (tarea 013).
create or replace function participante_buscar(p_codigo text)
returns jsonb
language sql stable security definer set search_path = public
as $$
  select jsonb_build_object(
           'codigo', c.codigo,
           'titulo', coalesce(nullif(btrim(w.titulo), ''), localizado(s.titulo, w.idioma_contenido, s.idioma_principal)),
           'idioma', w.idioma_contenido,
           'storyboard', jsonb_build_object('clave', s.clave))
    from workshop_conexiones c
    join workshop_asignaciones a on a.id = c.workshop_asignacion_id
    join workshops w on w.id = a.workshop_id
    join storyboards s on s.id = w.storyboard_id
   where c.codigo = upper(btrim(coalesce(p_codigo, ''))) and c.cerrada_en is null
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- REPORTE: una fila por asignación
-- ═════════════════════════════════════════════════════════════════════════════
-- El reporte de los talleres de una organización en un periodo, filtrado por programa, comunidad, lugar o audiencia.
-- Con los permisos de quien lo pide (SECURITY INVOKER). Cuenta las asignaciones agendadas en el periodo de los talleres
-- publicados alguna vez (no los borradores ni lo archivado). Reglas:
--   · realizada = tiene su cierre (uno por asignación);
--   · alcance: por cada par audiencia-lugar, el máximo de niñas y el de niños de sus asignaciones realizadas; se suman
--     los pares. Las audiencias abiertas cuentan asistencias, no alcance (cada turno suma su total);
--   · dosis: por par, las previstas y las realizadas;
--   · sin agendar: las de talleres publicados cuyo plazo toca el periodo y a las que aún les falta fecha, hora, lugar
--     o audiencia (no cuentan como previstas).
-- Cada fila lleva su taller (`workshop_id`) y su educador. Nunca datos de una persona que asiste.
create or replace function reporte_talleres(p_organizacion_id bigint, p_desde date, p_hasta date,
                                            p_programa_id bigint default null, p_comunidad_id bigint default null,
                                            p_lugar_id bigint default null, p_grupo_audiencia_id bigint default null)
returns jsonb
language sql stable security invoker set search_path = public
as $$
  with t as (
    select a.id, a.workshop_id, a.educador_id, a.fecha, a.hora_inicio,
           case when a.estado = 'CANCELADO' or w.estado = 'CANCELADO' then 'CANCELADO'
                when w.estado = 'FINALIZADO' or a.fecha < current_date then 'FINALIZADO'
                else w.estado::text end as estado,
           w.storyboard_id, a.lugar_id, a.grupo_audiencia_id, w.programa_id, w.jornada_id, a.asistentes_estimados,
           w.motivo_cancelacion, l.comunidad_id, coalesce(g.abierto, false) as abierto,
           a.iniciado_en, a.terminado_en, a.dispositivos_unidos
      from workshop_asignaciones a
      join workshops w on w.id = a.workshop_id
      left join lugares l on l.id = a.lugar_id
      left join grupos_audiencia g on g.id = a.grupo_audiencia_id
     where w.organizacion_id = p_organizacion_id
       and w.publicado_en is not null and w.estado <> 'ARCHIVADO'
       and a.fecha between p_desde and p_hasta
       and a.hora_inicio is not null and a.lugar_id is not null and a.grupo_audiencia_id is not null
       and (p_programa_id is null or w.programa_id = p_programa_id)
       and (p_comunidad_id is null or l.comunidad_id = p_comunidad_id)
       and (p_lugar_id is null or a.lugar_id = p_lugar_id)
       and (p_grupo_audiencia_id is null or a.grupo_audiencia_id = p_grupo_audiencia_id)
  ), sin_agendar as (
    select count(*)::int as n
      from workshop_asignaciones a
      join workshops w on w.id = a.workshop_id
      left join lugares l on l.id = a.lugar_id
     where w.organizacion_id = p_organizacion_id
       and w.publicado_en is not null and w.estado in ('PUBLICADO', 'FINALIZADO')
       and a.estado <> 'CANCELADO'
       and (a.fecha is null or a.hora_inicio is null or a.lugar_id is null or a.grupo_audiencia_id is null)
       and w.fecha_inicio <= p_hasta and w.fecha_fin >= p_desde
       and (p_programa_id is null or w.programa_id = p_programa_id)
       and (p_comunidad_id is null or l.comunidad_id = p_comunidad_id)
       and (p_lugar_id is null or a.lugar_id = p_lugar_id)
       and (p_grupo_audiencia_id is null or a.grupo_audiencia_id = p_grupo_audiencia_id)
  ), conectados as (
    -- El tiempo que estuvieron conectados los dispositivos aprobados (tarea 013), sumado por asignación.
    select c.workshop_asignacion_id as id, sum(p.segundos_conectado) filter (where p.aprobado_en is not null) as segundos
      from workshop_conexiones c
      join workshop_conexion_participantes p on p.workshop_conexion_id = c.id
     where c.workshop_asignacion_id in (select id from t)
     group by c.workshop_asignacion_id
  ), filas as (
    select t.*, f.id is not null as realizado, f.asistentes_reales, f.asistentes_ninas, f.asistentes_ninos,
           f.calificacion, f.participacion_grupo, f.claridad_contenido, t.dispositivos_unidos as dispositivos,
           coalesce(k.segundos, 0)::int as segundos_dispositivos,
           case when nullif(btrim(f.dificultades_grupo), '') is null then '[]'::jsonb
                else jsonb_build_array(f.dificultades_grupo) end as dificultades,
           case when nullif(btrim(f.material_faltante), '') is null then '[]'::jsonb
                else jsonb_build_array(f.material_faltante) end as material,
           case when f.id is not null and t.iniciado_en is not null and t.terminado_en is not null
                then round(extract(epoch from t.terminado_en - t.iniciado_en) / 60)::int end as minutos
      from t
      left join workshop_feedback f on f.workshop_asignacion_id = t.id
      left join conectados k on k.id = t.id
  ), pares as (
    select grupo_audiencia_id, lugar_id, count(*)::int as previstas, (count(*) filter (where realizado))::int as recibidas,
           max(asistentes_ninas) filter (where realizado) as ninas, max(asistentes_ninos) filter (where realizado) as ninos
      from filas
     where not abierto and grupo_audiencia_id is not null and lugar_id is not null
     group by grupo_audiencia_id, lugar_id
  )
  select jsonb_build_object(
    'resumen', (
      select jsonb_build_object(
               'previstos', count(*),
               'realizados', count(*) filter (where realizado),
               'cancelados', count(*) filter (where estado = 'CANCELADO'),
               'sin_realizar', count(*) filter (where estado = 'FINALIZADO' and not realizado),
               'sin_agendar', (select n from sin_agendar),
               'asistencias', coalesce(sum(asistentes_reales), 0),
               'asistencias_abiertos', coalesce(sum(asistentes_reales) filter (where abierto), 0),
               'minutos', coalesce(sum(minutos), 0),
               'talleres_con_dispositivos', count(*) filter (where dispositivos > 0),
               'dispositivos', coalesce(sum(dispositivos) filter (where dispositivos > 0), 0),
               'segundos_dispositivos', coalesce(sum(segundos_dispositivos), 0))
        from filas),
    'alcance', (
      select jsonb_build_object('total', coalesce(sum(ninas + ninos), 0), 'ninas', coalesce(sum(ninas), 0),
                                'ninos', coalesce(sum(ninos), 0))
        from pares),
    'pares', coalesce((
      select jsonb_agg(jsonb_build_object('grupo_audiencia_id', grupo_audiencia_id, 'lugar_id', lugar_id,
                                          'previstas', previstas, 'recibidas', recibidas, 'ninas', ninas, 'ninos', ninos)
                       order by grupo_audiencia_id, lugar_id)
        from pares), '[]'),
    'talleres', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', id, 'workshop_id', workshop_id, 'educador_id', educador_id,
               'fecha', fecha, 'estado', estado, 'storyboard_id', storyboard_id, 'lugar_id', lugar_id,
               'comunidad_id', comunidad_id, 'grupo_audiencia_id', grupo_audiencia_id, 'abierto', abierto,
               'programa_id', programa_id, 'jornada_id', jornada_id, 'asistentes_estimados', asistentes_estimados,
               'realizado', realizado, 'asistentes', asistentes_reales, 'ninas', asistentes_ninas, 'ninos', asistentes_ninos,
               'calificacion', calificacion, 'participacion', participacion_grupo, 'claridad', claridad_contenido,
               'minutos', minutos, 'dispositivos', dispositivos, 'segundos_dispositivos', segundos_dispositivos,
               'dificultades', dificultades, 'material', material,
               'motivo_cancelacion', motivo_cancelacion)
               order by fecha, hora_inicio, id)
        from filas), '[]'),
    'historial', coalesce((
      select jsonb_agg(jsonb_build_object('workshop_id', h.workshop_id, 'workshop_asignacion_id', h.workshop_asignacion_id,
                                          'tipo', h.tipo, 'fecha_anterior', h.fecha_anterior,
                                          'fecha_nueva', h.fecha_nueva, 'motivo', h.motivo, 'cuando', h.created_at)
                       order by h.created_at, h.id)
        from workshop_historial h
       where h.workshop_id in (select workshop_id from t)), '[]'))
$$;

-- ═════════════════════════════════════════════════════════════════════════════
-- PERMISOS DE EJECUCIÓN
-- ═════════════════════════════════════════════════════════════════════════════
do $$
declare f text;
begin
  -- Internas: nadie las llama por la API.
  foreach f in array array[
    'educador_asignacion(bigint[], bigint, text)', 'asignacion_cierra_conexion(bigint)'
  ] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;

  -- Educators, con la sesión de la cuenta.
  foreach f in array array[
    'educador_guia(bigint)', 'educador_iniciar(bigint)', 'educador_terminar(bigint)',
    'educador_guardar_feedback(bigint, jsonb)', 'educador_agendar(bigint, jsonb)', 'educador_agendar_otra(bigint)',
    'educador_quitar_asignacion(bigint)', 'educador_lugares_y_audiencias(bigint)'
  ] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

alter table workshops enable trigger user;
alter table workshop_asignaciones enable trigger user;
alter table workshop_conexiones enable trigger user;
alter table workshop_feedback enable trigger user;
