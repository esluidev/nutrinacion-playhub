-- 0025: las reglas por categoría y las funciones del catálogo, con etiquetas (Luis, 2026-11-29; los valores, en 0024).
--
--   · enfoques_de_categoria pasa a etiquetas_de_categoria; Alimentación suma NUTRICION y AVES.
--   · subcategoria_de_categoria: Alimentación suma GENERAL.
--   · sincronizar_storyboard lee `etiquetas` de la metadata de Player, y hogar_catalogo la devuelve con ese nombre:
--       { clave, slug, version_build, titulo, categoria, subcategoria, edicion, etiquetas, idiomas,
--         idioma_principal, duracion_min, portada, numero_escenas_hogar, escenas: [{ orden, carpeta, titulo }] }

alter table storyboards drop constraint storyboards_enfoques;
drop function enfoques_de_categoria(categoria_storyboard, etiqueta_storyboard[]);

create function etiquetas_de_categoria(p_categoria categoria_storyboard, p_etiquetas etiqueta_storyboard[])
returns boolean
language sql immutable
as $$
  select p_etiquetas <@ case p_categoria
    when 'ALIMENTACION'     then '{DIABETES,OBESIDAD,DESNUTRICION,ANEMIA,CELIAQUIA,ALERGIAS,HIPERTENSION,CARIES,NUTRICION,AVES}'::etiqueta_storyboard[]
    when 'ACTIVIDAD_FISICA' then '{OBESIDAD,SEDENTARISMO,DIABETES,HIPERTENSION,ASMA}'::etiqueta_storyboard[]
    when 'CUIDADO_PERSONAL' then '{DIABETES,PIE_DIABETICO,CARIES,CELIAQUIA,ALERGIAS,INFECCIONES,OBESIDAD}'::etiqueta_storyboard[]
    when 'SALUD_EMOCIONAL'  then '{DIABETES,CELIAQUIA,ALERGIAS,OBESIDAD,DESNUTRICION,AUTOESTIMA}'::etiqueta_storyboard[]
  end
$$;

alter table storyboards add constraint storyboards_etiquetas check (etiquetas_de_categoria(categoria, etiquetas));

create or replace function subcategoria_de_categoria(p_categoria categoria_storyboard, p_subcategoria subcategoria_storyboard)
returns boolean
language sql immutable
as $$
  select p_subcategoria is null or p_subcategoria = any (case p_categoria
    when 'ALIMENTACION'     then '{GENERAL,NUTRIENTES,HIDRATACION,CRECIMIENTO,ENERGIA,DIGESTION,PREVENCION,PROCESADOS,TEMPORADA}'::subcategoria_storyboard[]
    when 'ACTIVIDAD_FISICA' then '{PREVENCION,ENERGIA,CRECIMIENTO,FUERZA,COORDINACION,HIDRATACION}'::subcategoria_storyboard[]
    when 'CUIDADO_PERSONAL' then '{HIGIENE,PREVENCION,RUTINAS,HIDRATACION,PIEL,DESCANSO}'::subcategoria_storyboard[]
    when 'SALUD_EMOCIONAL'  then '{ACEPTACION,CREENCIAS,PREVENCION,MEDICINA,HABITOS}'::subcategoria_storyboard[]
  end)
$$;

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

  insert into storyboards (clave, slug, version_build, titulo, categoria, subcategoria, edicion, etiquetas,
                           idiomas, idioma_principal, duracion_min, numero_escenas, numero_escenas_hogar, portada)
  values (
    (p_metadata->>'clave')::uuid,
    p_metadata->>'slug',
    p_metadata->>'version_build',
    coalesce(p_metadata->'titulo', '{}'::jsonb),
    (p_metadata->>'categoria')::categoria_storyboard,
    nullif(p_metadata->>'subcategoria', '')::subcategoria_storyboard,
    (p_metadata->>'edicion')::edicion_storyboard,
    array(select jsonb_array_elements_text(coalesce(p_metadata->'etiquetas', '[]'::jsonb)))::etiqueta_storyboard[],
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
         etiquetas            = excluded.etiquetas,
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

-- El catálogo de la app del hogar (0007 y 0023), con `etiquetas`:
--   { storyboards: [{ clave, eje, slug, titulo, categoria, subcategoria, edicion, etiquetas, idiomas,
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
               'categoria', categoria, 'subcategoria', subcategoria, 'edicion', edicion, 'etiquetas', etiquetas,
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
