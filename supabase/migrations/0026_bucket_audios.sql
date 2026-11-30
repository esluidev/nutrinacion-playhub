-- 0026: los audios de los storyboards, en el bucket `audios` (Luis, 2026-11-29: `narracion` no decía qué guarda).
--
-- Las voces generadas de cada storyboard, en MP3 (48 kbps, mono), por storyboard e idioma, con su versión en el nombre:
--   audios/<clave del storyboard>/<idioma>/<clave>-v<versión>.mp3
-- Las sube scripts/generate_audio.py de Player (con la llave de servicio) y `audio.manifest.json` de cada storyboard
-- dice qué dice cada una y su versión. El runner las baja por su URL pública: nadie las lee de la base. Lectura
-- pública; solo el superadmin sube, cambia o borra. Una voz es un archivo de pocos KB: 1 MB por archivo basta.
--
-- Sustituye a `narracion` (0008), que no llegó a tener archivos.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('audios', 'audios', true, 1048576, array['audio/mpeg'])
on conflict (id) do nothing;

create policy audios_superadmin on storage.objects for all to authenticated
  using (bucket_id = 'audios' and (select public.es_superadmin()))
  with check (bucket_id = 'audios' and (select public.es_superadmin()));

drop policy if exists narracion_superadmin on storage.objects;
-- Storage no deja borrar de sus tablas sin pedirlo a propósito; el bucket está vacío.
set local storage.allow_delete_query = 'true';
delete from storage.buckets where id = 'narracion';
