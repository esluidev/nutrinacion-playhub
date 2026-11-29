-- 0023: cuántas escenas se juegan en casa (Luis, 2026-11-29).
--
-- El taller y el hogar usan el mismo storyboard. En casa el runner no muestra las escenas del taller en grupo (la
-- Bienvenida, la pausa de agua, el repaso y la Despedida, por su plantilla: apps/player/app/runner/escenasDelModo.ts),
-- y la tarjeta de la app del hogar dice cuántas se juegan ahí. Las cuenta Player al registrar el storyboard, porque la
-- base no conoce la plantilla de cada escena: `numero_escenas_hogar` queda en null hasta que Player lo registra o lo
-- actualiza.
--
-- La metadata de sincronizar_storyboard suma `numero_escenas_hogar`:
--   { clave, slug, version_build, titulo, categoria, subcategoria, edicion, enfoques_salud, idiomas,
--     idioma_principal, duracion_min, portada, numero_escenas_hogar, escenas: [{ orden, carpeta, titulo }] }
-- y hogar_catalogo la devuelve con cada storyboard.

alter table storyboards
  add column numero_escenas_hogar int,
  add constraint storyboards_escenas_hogar check (numero_escenas_hogar between 0 and numero_escenas);

create or replace function sincronizar_storyboard(p_metadata jsonb)
returns jsonb
language plpgsql
set search_path = public
as $$
declare
  v_escenas jsonb := coalesce(p_metadata->'escenas', '[]'::jsonb);
  v_id      bigint;
  v_nuevo   boolean;
  v_guia    bigint;
begin
  if not es_superadmin() then
    raise exception 'Solo el superadmin registra storyboards' using errcode = '42501';
  end if;

  insert into storyboards (clave, slug, version_build, titulo, categoria, subcategoria, edicion, enfoques_salud,
                           idiomas, idioma_principal, duracion_min, numero_escenas, numero_escenas_hogar, portada)
  values (
    (p_metadata->>'clave')::uuid,
    p_metadata->>'slug',
    p_metadata->>'version_build',
    coalesce(p_metadata->'titulo', '{}'::jsonb),
    (p_metadata->>'categoria')::categoria_storyboard,
    nullif(p_metadata->>'subcategoria', '')::subcategoria_storyboard,
    (p_metadata->>'edicion')::edicion_storyboard,
    array(select jsonb_array_elements_text(coalesce(p_metadata->'enfoques_salud', '[]'::jsonb)))::enfoque_salud[],
    array(select jsonb_array_elements_text(coalesce(p_metadata->'idiomas', '[]'::jsonb)))::idioma[],
    coalesce(p_metadata->>'idioma_principal', 'es')::idioma,
    (p_metadata->>'duracion_min')::int,
    jsonb_array_length(v_escenas),
    nullif(p_metadata->>'numero_escenas_hogar', '')::int,
    nullif(p_metadata->>'portada', ''))
  on conflict (clave) do update
     set slug                 = excluded.slug,
         version_build        = excluded.version_build,
         titulo               = excluded.titulo,
         categoria            = excluded.categoria,
         subcategoria         = excluded.subcategoria,
         edicion              = excluded.edicion,
         enfoques_salud       = excluded.enfoques_salud,
         idiomas              = excluded.idiomas,
         idioma_principal     = excluded.idioma_principal,
         duracion_min         = excluded.duracion_min,
         portada              = excluded.portada,
         numero_escenas       = excluded.numero_escenas,
         numero_escenas_hogar = excluded.numero_escenas_hogar
  returning id, (xmax = 0) into v_id, v_nuevo;

  select id into v_guia from guias where storyboard_id = v_id;

  -- Escenas de la guía, casadas por carpeta: las que ya no están se van; las demás se reordenan
  -- (primero a un rango libre, por el unique de orden) y las nuevas nacen sin guía.
  delete from guia_escenas
   where guia_id = v_guia
     and carpeta not in (select e->>'carpeta' from jsonb_array_elements(v_escenas) e);
  update guia_escenas set orden = orden + 1000 where guia_id = v_guia;
  insert into guia_escenas (guia_id, orden, carpeta, titulo)
  select v_guia, (e->>'orden')::int, e->>'carpeta', coalesce(e->'titulo', '{}'::jsonb)
    from jsonb_array_elements(v_escenas) e
  on conflict (guia_id, carpeta) do update
     set orden = excluded.orden,
         titulo = excluded.titulo;

  return jsonb_build_object('id', v_id, 'nuevo', v_nuevo);
end;
$$;

-- El catálogo de la app del hogar (0007), ahora con las escenas que se juegan en casa:
--   { storyboards: [{ clave, eje, slug, titulo, categoria, subcategoria, edicion, enfoques_salud, idiomas,
--                     idioma_principal, duracion_min, numero_escenas, numero_escenas_hogar, creado, portada }],
--     unidades: [{ id, titulo, descripcion, storyboards: [clave, …] }] }
create or replace function hogar_catalogo(p_pais text)
returns jsonb
language sql stable security definer set search_path = public
as $$
  with del_hogar as (
    select s.* from storyboards s
     where s.publicado_hogar and s.estado_publicacion = 'PUBLICADO' and s.organizacion_id is null
       and upper(coalesce(p_pais, '')) = any (s.paises_disponibles)
  ), unidades as (
    select u.id, u.titulo, u.descripcion, u.orden,
           jsonb_agg(h.clave order by us.orden) as storyboards
      from unidades_estudio u
      join unidad_estudio_storyboards us on us.unidad_estudio_id = u.id
      join del_hogar h on h.id = us.storyboard_id
     where u.publicada
     group by u.id
  )
  select jsonb_build_object(
    'storyboards', coalesce((
      select jsonb_agg(jsonb_build_object(
               'clave', clave, 'eje', replace(lower(categoria::text), '_', '-'), 'slug', slug, 'titulo', titulo,
               'categoria', categoria, 'subcategoria', subcategoria, 'edicion', edicion, 'enfoques_salud', enfoques_salud,
               'idiomas', idiomas, 'idioma_principal', idioma_principal, 'duracion_min', duracion_min,
               'numero_escenas', numero_escenas, 'numero_escenas_hogar', numero_escenas_hogar,
               'creado', created_at, 'portada', portada) order by slug)
        from del_hogar), '[]'::jsonb),
    'unidades', coalesce((
      select jsonb_agg(jsonb_build_object('id', id, 'titulo', titulo, 'descripcion', descripcion, 'storyboards', storyboards)
                       order by orden, id)
        from unidades), '[]'::jsonb))
$$;

revoke all on function sincronizar_storyboard(jsonb) from public, anon;
grant execute on function sincronizar_storyboard(jsonb) to authenticated;
revoke all on function hogar_catalogo(text) from public;
grant execute on function hogar_catalogo(text) to anon, authenticated;
