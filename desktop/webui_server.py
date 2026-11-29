#!/usr/bin/env python3
"""The local API the original Darkrooms web UI talks to.

The UI is the app's own HTML/CSS/JS (darkrooms_res/web). This process serves
it and answers /api/* with our M-Film / SpektraLab engine behind it.
"""
import argparse
import atexit
import hashlib
import json
import mimetypes
import os
import queue
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent / "webui"
FILMS = {}
GROUPS = []
STATE = {
    "settings": {
        "out_dir": str(Path.home() / "Pictures" / "M-Film"),
        "size": "full",
        "quality": 95,
        "date_stamp": False,
        "skip_existing": True,
        "power": "balanced",
        "ev": 0.0,
        "film_format_mm": 35.0,
        "open_when_done": False,
    },
    "library_dir": "",
    "source": None,
    "rolls": [],
    "clients": [],
    "lock": threading.Lock(),
    "job": None,
    "job_proc": None,
    "job_cancel": False,
    "engine": "mfilm-darkroom",
    "cache": Path.home() / ".cache" / "mfilm-darkrooms",
    "sizes": {},
}
MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def stop_job_process():
    proc = STATE.get("job_proc")
    if proc is not None and proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()


def _on_signal(signum, frame):
    stop_job_process()
    raise SystemExit(0)


atexit.register(stop_job_process)
signal.signal(signal.SIGTERM, _on_signal)
signal.signal(signal.SIGINT, _on_signal)


def load_films():
    global FILMS, GROUPS
    try:
        data = json.loads((ROOT / "films.json").read_text(encoding="utf-8"))
        GROUPS = data.get("groups", [])
        FILMS = {f["key"]: f for f in data.get("films", [])}
    except Exception as exc:
        print("films.json:", exc, file=sys.stderr)


def fmt_bytes(n):
    if n is None:
        return ""
    n = float(n)
    for unit in ["B", "KB", "MB", "GB", "TB"]:
        if n < 1024:
            return (f"{n:.1f}" if unit not in ("B", "KB") else f"{round(n)}") + " " + unit
        n /= 1024
    return f"{n:.1f} PB"


def monthday(value):
    m = re.match(r"^(\d{4})-(\d\d)-(\d\d)", value or "")
    if not m:
        return "Roll"
    return MONTHS[int(m.group(2)) - 1] + m.group(3)


def digits(value):
    m = re.search(r"(\d+)", value or "")
    return m.group(1) if m else ""


def raw_size(path):
    key = str(path)
    if key in STATE["sizes"]:
        return STATE["sizes"][key]
    size = (0, 0)
    try:
        out = subprocess.run([STATE["engine"], "--probe", key], capture_output=True,
                             text=True, timeout=30)
        parts = (out.stdout or "").split()
        if len(parts) >= 2:
            size = (int(parts[0]), int(parts[1]))
    except Exception:
        pass
    STATE["sizes"][key] = size
    return size


def scan_rolls(folder):
    folder = Path(folder)
    logs = sorted(folder.rglob("ROLL_*.TXT")) + sorted(folder.rglob("ROLL_*.txt"))
    rolls = []
    seen = set()
    for log in logs:
        if log in seen:
            continue
        seen.add(log)
        try:
            text = log.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        roll = film = loaded = ""
        exposures = 0
        listed = []
        for raw in text.splitlines():
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            if line.lower().startswith("roll") and "=" in line:
                roll = line.split("=", 1)[1].strip()
            elif line.lower().startswith("film") and "=" in line:
                film = line.split("=", 1)[1].strip()
            elif line.lower().startswith("exposures") and "=" in line:
                try:
                    exposures = int(line.split("=", 1)[1].strip())
                except ValueError:
                    exposures = 0
            elif line.lower().startswith("loaded") and "=" in line:
                loaded = line.split("=", 1)[1].strip()
            else:
                parts = line.split()
                if len(parts) >= 2 and parts[0].isdigit():
                    listed.append((int(parts[0]), parts[1],
                                   parts[3] if len(parts) > 3 else "",
                                   parts[4] if len(parts) > 4 else ""))
        if not listed:
            continue
        files = [p for p in log.parent.iterdir() if p.is_file() and p != log]
        by_name = {p.name.lower(): p for p in files}
        by_no = {digits(p.name): p for p in files}
        frames = []
        total = 0
        for no, name, tm, fstop in listed:
            match = by_name.get(name.lower()) or by_no.get(digits(name))
            exists = match is not None
            size = match.stat().st_size if exists else 0
            total += size
            frames.append({
                "no": no,
                "exists": exists,
                "name": name,
                "path": str(match) if exists else "",
                "time": tm,
                "fstop": fstop,
                "size": size,
            })
        if not any(f["exists"] for f in frames):
            continue
        info = FILMS.get(film, {})
        width = height = 0
        for f in frames:
            if f["exists"]:
                width, height = raw_size(f["path"])
                if width:
                    break
        rolls.append({
            "id": str(log),
            "number": roll or digits(log.stem),
            "first": loaded[:10],
            "last": loaded[:10],
            "film": film,
            "frames": frames,
            "present": sum(1 for f in frames if f["exists"]),
            "exposures": exposures or len(frames),
            "bytes": total,
            "kind": "log",
            "open": False,
            "folder": str(log.parent),
            "width": width,
            "height": height,
        })
    rolls.sort(key=lambda r: r["number"], reverse=True)
    if rolls:
        rolls[0]["open"] = True
    return rolls


def source_payload(folder):
    folder = Path(folder)
    rolls = STATE["rolls"]
    return {
        "id": "card:" + str(folder),
        "kind": "card",
        "label": "EOS_DIGITAL",
        "path": str(folder),
        "rolls": len(rolls),
        "raws": sum(r["present"] for r in rolls),
    }


def hello_payload():
    return {
        "settings": STATE["settings"],
        "library": {
            "films": {},
            "ready": len(FILMS),
            "want": len(FILMS),
            "dir": "",
            "release": "0.2.4",
        },
        "licence": {
            "full": True,
            "signed_in": True,
            "left": 99,
            "price": "",
            "per_day": 99,
            "frames_per_roll": 36,
            "selling": False,
            "email": "",
        },
        "workers": {"gentle": [1, 1], "balanced": [2, 2], "fast": [4, 4]},
        "cores": os.cpu_count() or 4,
        "ram": 16 * 1024 ** 3,
        "version": "0.2.4",
        "spaces": ["sRGB"],
    }


class Client:
    def __init__(self):
        self.q = queue.Queue()

    def send(self, event, data):
        self.q.put((event, data))


def broadcast(event, data):
    with STATE["lock"]:
        clients = list(STATE["clients"])
    for c in clients:
        c.send(event, data)


def send_rolls(client=None):
    source = STATE["source"]
    data = {
        "source": source or {"id": "", "kind": "folder", "label": "Folder", "path": ""},
        "rolls": STATE["rolls"],
        "notes": [],
    }
    if client:
        client.send("rolls", data)
    else:
        broadcast("rolls", data)


def open_source(body):
    folder = body.get("path") or STATE["library_dir"]
    if not folder:
        return
    STATE["library_dir"] = folder
    STATE["rolls"] = scan_rolls(folder)
    STATE["source"] = source_payload(folder)
    broadcast("scanning", {"label": STATE["source"]["label"]})
    time.sleep(0.15)
    broadcast("scan_progress", {"note": f"Found {len(STATE['rolls'])} rolls"})
    send_rolls()


def thumb_path(src, edge):
    src = str(src)
    try:
        mtime = os.path.getmtime(src)
    except OSError:
        mtime = 0
    key = hashlib.sha1(f"{src}|{edge}|{mtime}".encode()).hexdigest()[:24]
    out = STATE["cache"] / "thumbs" / f"{key}.jpg"
    if out.exists():
        return out
    out.parent.mkdir(parents=True, exist_ok=True)
    engine = STATE["engine"]
    cmd = [engine, "--thumb", src, "--thumb-out", str(out), "--thumb-edge", str(edge)]
    try:
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
    except Exception:
        return None
    return out if out.exists() else None


def serve_file(handler, path):
    path = Path(path)
    if not path.is_file():
        handler.send_error(404)
        return
    ctype = mimetypes.guess_type(str(path))[0] or "application/octet-stream"
    data = path.read_bytes()
    handler.send_response(200)
    handler.send_header("Content-Type", ctype)
    handler.send_header("Content-Length", str(len(data)))
    handler.send_header("Cache-Control", "no-cache")
    handler.end_headers()
    handler.wfile.write(data)


def output_status(body):
    out_dir = Path(body.get("out_dir") or STATE["settings"]["out_dir"])
    films = body.get("films") or {}
    rolls = {}
    for roll in STATE["rolls"]:
        film = films.get(roll["id"]) or roll["film"]
        info = FILMS.get(film, {})
        folder = out_dir / (monthday(roll["first"]) + " " + info.get("name", film).replace(" ", ""))
        frames = []
        for f in roll["frames"]:
            if not f["exists"]:
                continue
            if (folder / (Path(f["name"]).stem + ".jpg")).exists():
                frames.append(f["no"])
        if frames:
            rolls[roll["id"]] = {"name": folder.name, "folder": str(folder),
                                 "developed": len(frames), "frames": frames}
    probe = out_dir
    while not probe.exists() and probe.parent != probe:
        probe = probe.parent
    try:
        free = shutil.disk_usage(probe).free
    except OSError:
        free = 0
    return {"rolls": rolls, "free": free}


def job_thread(payload):
    print("JOB payload:", json.dumps(payload)[:1200], file=sys.stderr, flush=True)
    print("JOB state rolls:", [r["id"] for r in STATE["rolls"]], file=sys.stderr, flush=True)
    rolls = {r["id"]: r for r in STATE["rolls"]}
    settings = payload.get("options", {})
    out_dir = Path(payload.get("out_dir") or STATE["settings"]["out_dir"])
    out_dir.mkdir(parents=True, exist_ok=True)
    job_rolls = []
    frame_jobs = []
    for entry in payload.get("rolls", []):
        roll = rolls.get(entry.get("id"))
        if not roll:
            continue
        nos = entry.get("frames")
        selected = [f for f in roll["frames"] if f["exists"] and (nos is None or f["no"] in nos)]
        film = entry.get("film") or roll["film"]
        info = FILMS.get(film, {})
        folder = out_dir / (monthday(roll["first"]) + " " + (info.get("name", film).replace(" ", "")))
        folder.mkdir(parents=True, exist_ok=True)
        frames = []
        for f in selected:
            stem = Path(f["name"]).stem
            out = folder / (stem + ".jpg")
            skipped = bool(settings.get("skip_existing", True)) and out.exists()
            fid = f"{roll['id']}:{f['no']}"
            frames.append({"id": fid, "no": f["no"], "state": "skipped" if skipped else "pending",
                           "out": str(out), "src": f["path"], "film": film,
                           "roll": roll["id"], "ev": entry.get("ev", 0)})
            if not skipped:
                frame_jobs.append(frames[-1])
        job_rolls.append({"id": roll["id"], "film": film, "folder": str(folder), "frames": frames})
    total = sum(len(r["frames"]) for r in job_rolls)
    todo = len(frame_jobs)
    print("JOB total", total, "todo", todo, "job_rolls", len(job_rolls), file=sys.stderr, flush=True)
    if total == 0:
        broadcast("job_done", {"elapsed": 0, "rolls": []})
        return
    broadcast("job_start", {"total": total, "to_do": todo, "workers": 2, "rolls": job_rolls})
    started = time.time()
    done = 0
    for job in frame_jobs:
        if STATE["job_cancel"]:
            break
        cmd = [STATE["engine"], "--develop", job["src"], "--out", job["out"],
               "--film", job["film"],
               "--size", "3" if settings.get("size", "full") == "full" else "2",
               "--quality", str(settings.get("quality", 95)),
               "--exposure", str(settings.get("ev", 0)),
               "--film-format", str(settings.get("film_format_mm", STATE["settings"].get("film_format_mm", 35)))]
        if settings.get("date_stamp"):
            cmd.append("--stamp")
        if STATE.get("fast"):
            cmd.append("--no-spectral")
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        STATE["job_proc"] = proc
        stages = ["load", "expose", "soften", "glow", "colour", "grain", "save"]
        stage_i = 0
        while proc.poll() is None:
            if STATE["job_cancel"]:
                proc.terminate()
                break
            if stage_i < len(stages):
                broadcast("frame_stage", {"id": job["id"], "stage": stages[stage_i]})
                stage_i += 1
            elapsed = time.time() - started
            broadcast("job_progress", {"elapsed": elapsed, "eta": max(0, elapsed / max(1, done) * (todo - done))})
            time.sleep(0.45)
        stdout, stderr = proc.communicate()
        STATE["job_proc"] = None
        done += 1
        if proc.returncode == 0 and Path(job["out"]).exists():
            broadcast("frame_done", {"id": job["id"], "out": job["out"], "secs": 1.0})
        else:
            broadcast("frame_fail", {"id": job["id"], "error": (stderr or "develop failed").strip()[-400:]})
        elapsed = time.time() - started
        broadcast("job_progress", {"elapsed": elapsed, "eta": elapsed / max(1, done) * (todo - done)})
    if STATE["job_cancel"]:
        broadcast("job_cancelled", {"elapsed": time.time() - started})
    else:
        broadcast("job_done", {"elapsed": time.time() - started,
                               "rolls": [{"id": r["id"], "sheet": ""} for r in job_rolls]})
    STATE["job"] = None
    STATE["job_cancel"] = False


def fs_payload(query):
    path = Path(query.get("path", [str(Path.home())])[0] or str(Path.home()))
    try:
        path = path.resolve()
    except OSError:
        path = Path.home()
    entries = []
    try:
        for p in sorted(path.iterdir(), key=lambda x: (not x.is_dir(), x.name.lower())):
            if p.name.startswith("."):
                continue
            try:
                size = p.stat().st_size if p.is_file() else None
            except OSError:
                size = None
            entries.append({"name": p.name, "path": str(p), "kind": "dir" if p.is_dir() else "file", "size": size})
        error = ""
    except OSError as exc:
        error = str(exc)
    if os.name == "nt":
        places = [{"name": f"{d}:", "path": f"{d}:\\", "kind": "drive"} for d in "CDEFGHIJKLMNOPQRSTUVWXYZ" if Path(f"{d}:\\").exists()]
        places.insert(0, {"name": "Pictures", "path": str(Path.home() / "Pictures"), "kind": "drive"})
    else:
        places = [
            {"name": "Home", "path": str(Path.home()), "kind": "drive"},
            {"name": "Pictures", "path": str(Path.home() / "Pictures"), "kind": "drive"},
            {"name": "/", "path": "/", "kind": "drive"},
        ]
    return {
        "path": str(path),
        "parent": str(path.parent) if path.parent != path else None,
        "places": places,
        "entries": entries,
        "error": error,
    }


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        query = urllib.parse.parse_qs(parsed.query)
        if path == "/api/events":
            return self.events()
        if path == "/api/thumb":
            src = query.get("p", [""])[0]
            edge = int(query.get("w", ["360"])[0] or 360)
            out = thumb_path(src, edge)
            if not out:
                self.send_error(404)
                return
            return serve_file(self, out)
        if path == "/api/image":
            src = query.get("p", [""])[0]
            if Path(src).is_file():
                return serve_file(self, src)
            out = thumb_path(src, int(query.get("w", ["1600"])[0] or 1600))
            if not out:
                self.send_error(404)
                return
            return serve_file(self, out)
        if path == "/api/settings":
            return self.json(STATE["settings"])
        if path == "/api/fs":
            return self.json(fs_payload(query))
        if path == "/api/output_status":
            return self.json({"rolls": {}, "free": 0})
        if path == "/api/diag":
            return self.json({"engine": STATE["engine"]})
        if path.startswith("/api/"):
            return self.json({})
        rel = "index.html" if path in ("", "/") else path.lstrip("/")
        target = (ROOT / rel).resolve()
        if ROOT.resolve() not in target.parents and target != ROOT.resolve():
            self.send_error(403)
            return
        return serve_file(self, target)

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        length = int(self.headers.get("Content-Length", "0") or 0)
        raw = self.rfile.read(length) if length else b"{}"
        try:
            body = json.loads(raw or b"{}")
        except Exception:
            body = {}
        path = parsed.path
        if path == "/api/source/open":
            open_source(body)
            return self.json({"ok": True})
        if path == "/api/develop":
            STATE["job_cancel"] = False
            thr = threading.Thread(target=job_thread, args=(body,), daemon=True)
            STATE["job"] = thr
            thr.start()
            return self.json({"ok": True})
        if path == "/api/cancel":
            STATE["job_cancel"] = True
            return self.json({"ok": True})
        if path == "/api/settings":
            STATE["settings"].update(body)
            return self.json(STATE["settings"])
        if path == "/api/mkdir":
            parent = Path(body.get("parent", str(Path.home())))
            name = body.get("name", "")
            target = parent / name
            target.mkdir(parents=True, exist_ok=True)
            return self.json({"path": str(target)})
        if path == "/api/reveal":
            target = body.get("path") or STATE["settings"]["out_dir"]
            if os.name == "nt":
                os.startfile(str(target))
            else:
                subprocess.Popen(["xdg-open", str(target)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return self.json({"ok": True})
        if path == "/api/output_status":
            return self.json(output_status(body))
        return self.json({"ok": True})

    def json(self, obj):
        data = json.dumps(obj).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def events(self):
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "keep-alive")
        self.end_headers()
        client = Client()
        with STATE["lock"]:
            STATE["clients"].append(client)
        try:
            client.send("hello", hello_payload())
            if STATE["library_dir"]:
                STATE["rolls"] = scan_rolls(STATE["library_dir"])
                STATE["source"] = source_payload(STATE["library_dir"])
                client.send("sources", [STATE["source"]])
            while True:
                try:
                    event, data = client.q.get(timeout=20)
                except queue.Empty:
                    self.wfile.write(b": ping\n\n")
                    self.wfile.flush()
                    continue
                payload = f"event: {event}\ndata: {json.dumps(data)}\n\n".encode()
                self.wfile.write(payload)
                self.wfile.flush()
        except Exception:
            pass
        finally:
            with STATE["lock"]:
                if client in STATE["clients"]:
                    STATE["clients"].remove(client)


def main():
    global ROOT
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=str(ROOT))
    parser.add_argument("--library", default="")
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--engine", default="")
    parser.add_argument("--no-spectral", action="store_true")
    args = parser.parse_args()
    ROOT = Path(args.root).resolve()
    load_films()
    STATE["fast"] = args.no_spectral
    if args.engine:
        STATE["engine"] = args.engine
    else:
        STATE["engine"] = shutil.which("mfilm-darkroom") or str(Path.home() / "mfilm-darkroom")
    if args.library:
        STATE["library_dir"] = args.library
        STATE["rolls"] = scan_rolls(args.library)
        STATE["source"] = source_payload(args.library)
    STATE["cache"].mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"READY {server.server_address[1]}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
