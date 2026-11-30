#!/usr/bin/env python3
"""Genera en lote las voces de un storyboard con VoiceBox y las sube al bucket `audios`.

La narración vive en los propios JSON del storyboard (storyboard.json, datos.json
y scenes/*/scene.json): cada texto narrado trae lo que se ve (`text`), lo que se
dice (`voice`) y la clave de su grabación (`audio`). Este script recorre esos
JSON y, por idioma y clave, graba lo que se dice, lo pasa a MP3 (48 kbps, mono)
y lo sube a Supabase Storage (decisión 005; Luis, 2026-11-29):

    audios/<clave del storyboard>/<idioma>/<clave>-v<versión>.mp3

`audio.manifest.json`, en la carpeta del storyboard, anota por idioma lo que dice
cada grabación y su versión: el runner arma con eso la dirección de cada voz. Si
lo que se dice cambia (o con --force), la grabación nueva lleva la versión
siguiente y la anterior se borra del bucket: un aparato que guardó la vieja pide
la nueva por su nombre y en el bucket no queda nada desactualizado. Una clave que
ya no está en los JSON se borra del bucket y del manifiesto.

Uso completo: scripts/README.md. El formato: la skill playhub-storyboard-games
(references/estructura.md, «Textos narrados»).

VoiceBox (http://127.0.0.1:17493) genera de forma asíncrona; por línea:
  POST /generate            -> id de la generación (status "generating")
  GET  /history/{id}         -> consulta hasta "completed" / "failed"
  GET  /history/{id}/export-audio  -> descarga el wav

Storage: la dirección de Supabase (--supabase-url, o SUPABASE_URL) y su llave de
servicio en SUPABASE_SERVICE_ROLE_KEY (nunca en la línea de comandos). En local,
las dos salen de `supabase status`.

Uso:
  python3 scripts/generate_audio.py content/storyboards/alimentacion/el-huevo
  python3 scripts/generate_audio.py --all
  --locale es|all     idioma(s) a generar (por defecto, los del storyboard)
  --force             volver a grabar aunque lo que se dice no haya cambiado
  --concurrency N     generaciones en paralelo (por defecto: 3)
  --profile-id ID     fijar el perfil de voz
  --base-url URL      URL de VoiceBox (por defecto: http://127.0.0.1:17493)
  --supabase-url URL  URL de Supabase (por defecto: SUPABASE_URL)
  --dry-run           listar lo que se haría, sin grabar, subir ni borrar nada
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

DEFAULT_BASE_URL = "http://127.0.0.1:17493"
POLL_INTERVAL_S = 0.5
# Con VoiceBox en la CPU, una frase de diez segundos puede tardar varios minutos.
POLL_TIMEOUT_S = 900
BUCKET = "audios"
MANIFEST = "audio.manifest.json"
# Voz en MP3 a 48 kbps y en mono: suena bien y pesa unos 0,36 MB por minuto (Luis, 2026-11-29).
MP3_BITRATE = "48k"
# El nombre cambia con cada versión: lo guardado en un aparato nunca caduca.
CACHE_CONTROL = "max-age=31536000"


# ── HTTP (solo la biblioteca estándar: sin pip install) ─────────────────────
def _request(method: str, url: str, payload: dict | None = None, timeout: int = 30) -> bytes:
    data = json.dumps(payload).encode() if payload is not None else None
    headers = {"Content-Type": "application/json"} if data else {}
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def api_get(base: str, path: str) -> dict:
    return json.loads(_request("GET", base + path))


def api_post(base: str, path: str, payload: dict) -> dict:
    try:
        return json.loads(_request("POST", base + path, payload))
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"{e.code} {e.read().decode(errors='replace')}") from e


# ── El bucket ───────────────────────────────────────────────────────────────
class Bucket:
    """Sube y borra en `audios` con la llave de servicio (la política del bucket deja escribir al superadmin)."""

    def __init__(self, supabase_url: str, key: str):
        self.base = f"{supabase_url.rstrip('/')}/storage/v1/object/{BUCKET}/"
        self.headers = {"Authorization": f"Bearer {key}", "apikey": key}

    def _url(self, path: str) -> str:
        return self.base + urllib.parse.quote(path)

    def upload(self, path: str, data: bytes) -> None:
        headers = {**self.headers, "Content-Type": "audio/mpeg", "x-upsert": "true", "cache-control": CACHE_CONTROL}
        req = urllib.request.Request(self._url(path), data=data, method="POST", headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=60):
                pass
        except urllib.error.HTTPError as e:
            raise RuntimeError(f"no se pudo subir {path}: {e.code} {e.read().decode(errors='replace')}") from e

    def delete(self, path: str) -> None:
        req = urllib.request.Request(self._url(path), method="DELETE", headers=self.headers)
        try:
            with urllib.request.urlopen(req, timeout=30):
                pass
        except urllib.error.HTTPError as e:
            body = e.read().decode(errors="replace")
            # Ya no estaba: nada que borrar (Storage responde 400 con «not_found» en el cuerpo).
            if e.code == 404 or "not_found" in body:
                return
            raise RuntimeError(f"no se pudo borrar {path}: {e.code} {body}") from e


def file_name(key: str, version: int) -> str:
    """El nombre de una grabación: su clave y su versión (`descubrimiento-intro-v2.mp3`)."""
    return f"{key}-v{version}.mp3"


def remote_path(story_key: str, locale: str, key: str, version: int) -> str:
    return f"{story_key}/{locale}/{file_name(key, version)}"


# ── Perfil de voz ───────────────────────────────────────────────────────────
def pick_profile(base: str, locale: str, override: str | None, name: str | None = None) -> dict:
    """La voz: la de --profile-id; si no, la de `narration.profile` del storyboard (su nombre en VoiceBox); si no,
    la primera del idioma."""
    profiles = api_get(base, "/profiles")
    if not profiles:
        sys.exit("VoiceBox no tiene perfiles de voz: crea uno primero.")
    if override:
        match = next((p for p in profiles if p["id"] == override), None)
        if not match:
            sys.exit(f"No existe el perfil {override}.")
        return match
    if name:
        match = next((p for p in profiles if p["name"].strip().lower() == name.strip().lower()), None)
        if not match:
            sys.exit(f"VoiceBox no tiene la voz «{name}» que pide el storyboard.")
        return match
    return next((p for p in profiles if p.get("language") == locale), profiles[0])


# ── Una línea: grabar -> esperar -> descargar el wav ───────────────────────
def generate_wav(base: str, params: dict, dest: Path) -> float:
    created = api_post(base, "/generate", params)
    gen_id = created["id"]
    deadline = time.time() + POLL_TIMEOUT_S
    while True:
        record = api_get(base, f"/history/{gen_id}")
        status = record.get("status")
        if status == "completed":
            break
        if status == "failed":
            raise RuntimeError(record.get("error") or "la generación falló")
        if time.time() > deadline:
            raise RuntimeError(f"sin respuesta después de {POLL_TIMEOUT_S}s (estado: {status})")
        time.sleep(POLL_INTERVAL_S)
    dest.write_bytes(_request("GET", f"{base}/history/{gen_id}/export-audio", timeout=120))
    return float(record.get("duration") or 0.0)


def to_mp3(wav: Path, mp3: Path) -> None:
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-ac", "1", "-codec:a", "libmp3lame", "-b:a", MP3_BITRATE, str(mp3)],
        check=True,
    )


# ── Los JSON del storyboard -> lista de trabajo ─────────────────────────────
def is_narrated(value) -> bool:
    return isinstance(value, dict) and "text" in value


def localized(value, locale: str) -> str:
    if isinstance(value, str):
        return value.strip()
    if isinstance(value, dict):
        text = value.get(locale) or value.get("es") or next(iter(value.values()), "")
        return str(text).strip()
    return ""


def collect_lines(node, where: str, out: list) -> None:
    """Los textos narrados con grabación (`audio`), con dónde están."""
    if is_narrated(node):
        if node.get("audio"):
            out.append((where, node))
        return
    if isinstance(node, list):
        for i, child in enumerate(node):
            collect_lines(child, f"{where}[{i}]", out)
    elif isinstance(node, dict):
        for key, child in node.items():
            collect_lines(child, f"{where}.{key}", out)


def storyboard_root(path: Path) -> Path:
    return path.parent if path.name == "storyboard.json" else path


def storyboard_files(root: Path) -> list[Path]:
    return [root / "storyboard.json", root / "datos.json", *sorted((root / "scenes").glob("*/scene.json"))]


def read_manifest(root: Path) -> dict:
    path = root / MANIFEST
    return json.loads(path.read_text()) if path.exists() else {}


def write_manifest(root: Path, manifest: dict) -> None:
    ordered = {locale: dict(sorted(lines.items())) for locale, lines in sorted(manifest.items()) if lines}
    (root / MANIFEST).write_text(json.dumps(ordered, ensure_ascii=False, indent=2) + "\n")


def build_jobs(root: Path, locales: list[str] | None, force: bool):
    """Por idioma, cada clave con lo que dice y su versión nueva; y las claves que ya no están (para borrarlas)."""
    story = json.loads((root / "storyboard.json").read_text())
    want = locales or story.get("languages") or [story.get("defaultLanguage", "es")]
    manifest = read_manifest(root)
    found: list = []
    for path in storyboard_files(root):
        if path.exists():
            collect_lines(json.loads(path.read_text()), str(path.relative_to(root)), found)
    jobs, orphans, errors = [], [], []
    for locale in want:
        said = manifest.get(locale, {})
        lines: dict[str, tuple[str, str]] = {}
        for where, node in found:
            key = node["audio"]
            text = localized(node.get("voice") or node["text"], locale)
            if key in lines and lines[key][0] != text:
                errors.append(f"[{locale}] «{key}» dice dos cosas: {lines[key][1]} y {where}")
                continue
            lines[key] = (text, where)
        for key, (text, _where) in sorted(lines.items()):
            before = said.get(key)
            if not text or (before and before.get("dice") == text and not force):
                continue
            version = (before["version"] + 1) if before else 1
            jobs.append({"locale": locale, "key": key, "text": text, "version": version,
                         "previous": before["version"] if before else None})
        orphans += [(locale, key, line["version"]) for key, line in said.items() if key not in lines]
    return story, manifest, jobs, orphans, errors


def gen_params(narration: dict, language: str, text: str, profile_id: str) -> dict:
    params = {
        "profile_id": profile_id,
        "text": text,
        "language": language,
        "engine": narration.get("engine", "qwen"),
        "personality": narration.get("personality", False),
        "instruct": narration.get("instruct"),
    }
    seed = narration.get("seed")
    if seed is not None:
        params["seed"] = seed
    return {k: v for k, v in params.items() if v is not None}


def find_storyboards(app_root: Path) -> list[Path]:
    return sorted(p.parent for p in (app_root / "content" / "storyboards").glob("*/*/storyboard.json"))


def main() -> int:
    ap = argparse.ArgumentParser(description="Genera las voces de los storyboards y las sube al bucket audios.")
    ap.add_argument("storyboards", nargs="*", type=Path, help="carpeta del storyboard o su storyboard.json")
    ap.add_argument("--all", action="store_true", help="todos los storyboards de content/")
    ap.add_argument("--locale", default=None, help="idioma a generar (por defecto, los del storyboard)")
    ap.add_argument("--force", action="store_true", help="volver a grabar aunque lo que se dice no haya cambiado")
    ap.add_argument("--concurrency", type=int, default=3)
    ap.add_argument("--profile-id", default=None)
    ap.add_argument("--base-url", default=DEFAULT_BASE_URL)
    ap.add_argument("--supabase-url", default=os.environ.get("SUPABASE_URL"))
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    base = args.base_url.rstrip("/")
    roots = [storyboard_root(p) for p in args.storyboards]
    if args.all:
        roots += find_storyboards(Path(__file__).resolve().parents[1])
    if not roots:
        ap.error("pasa la carpeta de un storyboard o --all")

    bucket = None
    if not args.dry_run:
        # Todo lo que hace falta, antes de grabar nada: que falle de una vez y no línea por línea.
        if not shutil.which("ffmpeg"):
            sys.exit("Falta ffmpeg para pasar las voces a MP3 (brew install ffmpeg).")
        key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY")
        if not args.supabase_url or not key:
            sys.exit("Faltan la URL de Supabase (--supabase-url o SUPABASE_URL) y SUPABASE_SERVICE_ROLE_KEY (supabase status).")
        bucket = Bucket(args.supabase_url, key)
        try:
            api_get(base, "/health")
        except Exception as e:  # noqa: BLE001
            sys.exit(f"VoiceBox no responde en {base}: {e}")

    locales = [args.locale] if args.locale and args.locale != "all" else None
    profiles_cache: dict[str, dict] = {}
    total_ok = total_fail = total_skip = total_gone = 0
    lock = threading.Lock()

    for root in roots:
        if not (root / "storyboard.json").exists():
            print(f"✗ {root}: no tiene storyboard.json")
            total_fail += 1
            continue
        story, manifest, jobs, orphans, errors = build_jobs(root, locales, args.force)
        name = story.get("slug", root.name)
        story_key = story["key"]
        narration = story.get("narration", {})
        for error in errors:
            print(f"  ✗ {name}: {error}")
        total_fail += len(errors)
        if not jobs and not orphans:
            print(f"• {name}: nada que grabar (todo al día; --force para rehacer)")
            continue
        print(f"\n▶ {name}: {len(jobs)} grabación(es), {len(orphans)} que ya no se usan")

        if args.dry_run:
            for job in jobs:
                print(f"  grabaría [{job['locale']}] {file_name(job['key'], job['version'])}: {job['text']}")
            for locale, key, version in orphans:
                print(f"  borraría [{locale}] {file_name(key, version)}")
            total_skip += len(jobs) + len(orphans)
            continue

        # Las claves que ya no están en los JSON: fuera del bucket y del manifiesto.
        for locale, key, version in orphans:
            try:
                bucket.delete(remote_path(story_key, locale, key, version))
                del manifest[locale][key]
                total_gone += 1
                print(f"  − [{locale}] {file_name(key, version)}")
            except Exception as e:  # noqa: BLE001
                total_fail += 1
                print(f"  ✗ [{locale}] {key}: {e}")
        write_manifest(root, manifest)

        for locale in {j["locale"] for j in jobs}:
            if locale not in profiles_cache:
                p = pick_profile(base, locale, args.profile_id, narration.get("profile"))
                profiles_cache[locale] = p
                print(f"  voz [{locale}]: {p['name']} ({p['id']}) · motor={narration.get('engine', 'qwen')}")

        def work(job):
            locale = job["locale"]
            with tempfile.TemporaryDirectory() as tmp:
                wav, mp3 = Path(tmp) / "voz.wav", Path(tmp) / "voz.mp3"
                params = gen_params(narration, locale, job["text"], profiles_cache[locale]["id"])
                duration = generate_wav(base, params, wav)
                to_mp3(wav, mp3)
                data = mp3.read_bytes()
            # Primero la nueva; la anterior se borra solo si la nueva ya está arriba.
            bucket.upload(remote_path(story_key, locale, job["key"], job["version"]), data)
            if job["previous"]:
                bucket.delete(remote_path(story_key, locale, job["key"], job["previous"]))
            with lock:
                manifest.setdefault(locale, {})[job["key"]] = {"dice": job["text"], "version": job["version"]}
                write_manifest(root, manifest)
            return duration, len(data)

        with ThreadPoolExecutor(max_workers=max(1, args.concurrency)) as pool:
            futures = {pool.submit(work, j): j for j in jobs}
            for fut in as_completed(futures):
                job = futures[fut]
                try:
                    duration, size = fut.result()
                    total_ok += 1
                    print(f"  ✓ [{job['locale']}] {file_name(job['key'], job['version'])}  ({duration:.1f}s, {size / 1024:.0f} KB)")
                except Exception as e:  # noqa: BLE001
                    total_fail += 1
                    print(f"  ✗ [{job['locale']}] {job['key']}: {e}")

    print(f"\nListo. {total_ok} grabadas, {total_gone} borradas, {total_fail} con error, {total_skip} en simulacro.")
    return 1 if total_fail else 0


if __name__ == "__main__":
    raise SystemExit(main())
