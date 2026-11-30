# scripts/generate_audio.py — voces de un storyboard (VoiceBox → bucket `audios`)

Graba en lote la narración de un storyboard y la sube a Supabase Storage. La narración está en sus propios JSON (`storyboard.json`, `datos.json` y `scenes/*/scene.json`): cada texto narrado trae lo que se ve (`text`), lo que se dice (`voice`) y la clave de su grabación (`audio`). Por idioma y clave, el script graba lo que se dice con VoiceBox, lo pasa a MP3 (48 kbps, mono) con ffmpeg y lo sube al bucket `audios`:

```text
audios/<clave del storyboard>/<idioma>/<clave>-v<versión>.mp3
```

En la carpeta del storyboard deja `audio.manifest.json`, que dice por idioma qué dice cada grabación y su versión. El runner arma con eso la dirección de cada voz (`app/runner/audio/voces.ts`). Las grabaciones no van en el build ni en el repositorio. Solo usa la biblioteca estándar de Python 3.

El formato de los textos está en `../../../skills/playhub-storyboard-games/references/estructura.md` (raíz de PlayHub), «Textos narrados». Lo esencial:

- El runner busca la grabación por su clave, no por el texto: cambiar lo que se ve no la pierde.
- Sin `voice`, se dice el `text`.
- Una clave dice siempre lo mismo. Si dos textos usan la misma clave para decir cosas distintas, el script lo marca como error y no la graba.
- La voz del storyboard va en `storyboard.json`, en `narration`: `profile` (el nombre de la voz en VoiceBox, por ejemplo «Nishi Elevenlabs»), `engine`, `personality`, `seed` (la misma en todas las líneas, para que la voz no cambie entre una y otra) e `instruct`. Una voz clonada corre con `engine: "qwen"` (`qwen_custom_voice` rechaza perfiles clonados).

## Versiones

- Una clave nueva se graba como `v1`.
- Si lo que dice cambia en el JSON (o con `--force`), se graba la versión siguiente (`v2`, `v3`…), se sube y después se borra la anterior. Un aparato que guardó la vieja pide la nueva por su nombre, y en el bucket no queda nada desactualizado.
- Si una clave ya no está en los JSON, su grabación se borra del bucket y del manifiesto.
- Si no cambió nada, no se graba ni se sube nada.

## Requisitos

- VoiceBox corriendo (por defecto en `http://127.0.0.1:17493`) con un perfil de voz y su modelo cargado: sin modelo, las grabaciones se quedan en «generando».
- ffmpeg (`brew install ffmpeg`).
- La dirección de Supabase en `SUPABASE_URL` (o `--supabase-url`) y su llave de servicio en `SUPABASE_SERVICE_ROLE_KEY`, nunca en la línea de comandos. En local, las dos salen de `supabase status` (`API_URL` y `SERVICE_ROLE_KEY`). En la nube, solo con autorización de Luis.
- Python 3 (probado con 3.11).

## Uso

```bash
cd apps/player
export SUPABASE_URL=http://127.0.0.1:54331
export SUPABASE_SERVICE_ROLE_KEY=…   # supabase status
python3 scripts/generate_audio.py content/storyboards/<eje>/<storyboard> --dry-run
python3 scripts/generate_audio.py content/storyboards/<eje>/<storyboard>
python3 scripts/generate_audio.py --all       # todos los storyboards de content/
```

| Opción | Por defecto | Para qué |
|---|---|---|
| `--locale es` \| `--locale all` | los del storyboard | Qué idiomas grabar |
| `--force` | no | Volver a grabar aunque lo que se dice no haya cambiado (sube la versión siguiente) |
| `--concurrency N` | `3` | Grabaciones en paralelo |
| `--profile-id ID` | automático | Fijar el perfil de voz |
| `--base-url URL` | `http://127.0.0.1:17493` | URL de VoiceBox |
| `--supabase-url URL` | `SUPABASE_URL` | URL de Supabase |
| `--dry-run` | no | Listar lo que se grabaría y se borraría, sin VoiceBox ni Supabase |

- **Voz:** la de `--profile-id`; si no, la de `narration.profile`; si no, la primera cuyo `language` coincide con el idioma (con varias, el resultado no es determinista).
- **Tiempo:** cada línea espera hasta 15 minutos. Con VoiceBox en la CPU una frase tarda casi un minuto por segundo de voz: graba con `--concurrency 1` para que las que esperan en la fila no se pasen del tiempo.
- Imprime `✓`, `−` y `✗` por línea, con la duración y el peso de cada MP3, y sale con código distinto de 0 si alguna falló.
- Por línea: `POST /generate` devuelve un id; se consulta `GET /history/{id}` hasta `completed` y `GET /history/{id}/export-audio` descarga el `.wav` (16 bits, mono, 24 kHz), que se convierte a MP3 en una carpeta temporal. `GET /profiles` lista las voces.
