-- 0027: la subcategoría GENERAL (0024) pasa a llamarse DESCUBRIMIENTO (Luis, 2026-11-30: la de «El Huevo»).
--
-- Se renombra el valor, no se suma otro: GENERAL solo existía para el huevo, y lo que ya lo usaba queda en
-- DESCUBRIMIENTO. La regla por categoría lo nombra en texto, así que se vuelve a escribir con el nombre nuevo.

alter type subcategoria_storyboard rename value 'GENERAL' to 'DESCUBRIMIENTO';

create or replace function subcategoria_de_categoria(p_categoria categoria_storyboard, p_subcategoria subcategoria_storyboard)
returns boolean
language sql immutable
as $$
  select p_subcategoria is null or p_subcategoria = any (case p_categoria
    when 'ALIMENTACION'     then '{DESCUBRIMIENTO,NUTRIENTES,HIDRATACION,CRECIMIENTO,ENERGIA,DIGESTION,PREVENCION,PROCESADOS,TEMPORADA}'::subcategoria_storyboard[]
    when 'ACTIVIDAD_FISICA' then '{PREVENCION,ENERGIA,CRECIMIENTO,FUERZA,COORDINACION,HIDRATACION}'::subcategoria_storyboard[]
    when 'CUIDADO_PERSONAL' then '{HIGIENE,PREVENCION,RUTINAS,HIDRATACION,PIEL,DESCANSO}'::subcategoria_storyboard[]
    when 'SALUD_EMOCIONAL'  then '{ACEPTACION,CREENCIAS,PREVENCION,MEDICINA,HABITOS}'::subcategoria_storyboard[]
  end)
$$;
