-- 0028: los permisos de la nube, iguales a los de local (2026-11-30: en la nube no se podía entrar a Player).
--
-- Las migraciones daban por hecho los privilegios por defecto de Supabase en local: cada tabla, secuencia y función
-- nueva del esquema public queda abierta a anon, authenticated y service_role, y la RLS (activa en todas las tablas)
-- decide qué filas ve cada uno; las migraciones solo quitan o recortan por columna lo que no debe salir (perfiles,
-- educadores, enlaces_de_correo, hogar_perfiles). Un proyecto nuevo en la nube ya no los da: ahí ni anon ni
-- authenticated tenían permiso sobre ninguna tabla, y service_role no podía ejecutar 59 funciones. Esta migración da
-- explícitamente lo que local ya tiene (en local no cambia nada) y deja los mismos privilegios por defecto, para que
-- lo que creen las migraciones siguientes se comporte igual en los dos sitios.

-- Las tablas que la RLS deja leer y escribir a quien toca.
grant select, insert, update, delete on
  comunidades, configuraciones, educador_grupo_miembros, educador_grupos, grupos_audiencia, guia_escenas, guias,
  invitaciones, jornadas, lugares, organizacion_administradores, organizacion_colaboradores, organizacion_licencias,
  organizaciones, paises, plantillas_correo, programas, storyboards, tipos_organizacion, unidad_estudio_storyboards,
  unidades_estudio, workshop_asignaciones, workshop_conexion_participantes, workshop_conexiones, workshop_feedback,
  workshop_historial, workshops
to anon, authenticated;

-- perfiles se lee entero (0005 le quitó escribir y 0005 y 0017 dejan cambiar solo algunas columnas). educadores,
-- enlaces_de_correo y hogar_perfiles se quedan como están: sus permisos por columna ya los dan 0005, 0013 y 0019.
grant select on perfiles to anon, authenticated;

-- service_role (las Edge Functions y los scripts con la llave de servicio) lo puede todo, como en local.
grant select, insert, update, delete on all tables in schema public to service_role;
grant execute on all functions in schema public to service_role;

grant usage, select, update on all sequences in schema public to anon, authenticated, service_role;

-- Lo que se cree desde ahora, igual que en local.
alter default privileges for role postgres in schema public
  grant select, insert, update, delete on tables to anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  grant usage, select, update on sequences to anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  grant execute on functions to anon, authenticated, service_role;
