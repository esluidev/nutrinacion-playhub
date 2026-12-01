-- 0030: un taller publicado que nadie ha empezado vuelve a borrador o a revisión (tarea 030, Luis, 2026-12-01: «si un
-- taller aún no se ha dado se puede cancelar, poner como borrador o en revisión»).
--
-- Hasta aquí, publicado solo pasaba a finalizado o cancelado (0004). Ahora también vuelve a borrador o a revisión
-- mientras ninguna de sus asignaciones se ha empezado: sus educadores dejan de verlo en Educators (`educador_workshops`
-- solo da lo publicado, finalizado o cancelado) y lo vuelven a ver al publicarlo. Sus asignaciones se quedan como
-- estaban. El resto del ciclo, igual que en 0029.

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
    when 'PUBLICADO'   then '{BORRADOR,EN_REVISION,FINALIZADO,CANCELADO}'
    when 'FINALIZADO'  then '{PUBLICADO,ARCHIVADO}'
    when 'CANCELADO'   then '{PUBLICADO,ARCHIVADO}'
  end::estado_workshop[];
  if not new.estado = any (v_permitidas) then
    raise exception 'Un workshop % no pasa a %', lower(old.estado::text), lower(new.estado::text);
  end if;

  -- Publicado y sin empezar, vuelve a prepararse: sus educadores dejan de verlo hasta que se publique otra vez.
  if old.estado = 'PUBLICADO' and new.estado in ('BORRADOR', 'EN_REVISION') and workshop_empezado(new.id) then
    raise exception 'Ya se empezó: no vuelve a borrador ni a revisión';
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
