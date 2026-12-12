#!/usr/bin/env python3
"""Gerry Command Station agent — local only, stdlib only.

Serves the panel UI, real metrics (psutil if present, else stdlib),
photos from a local folder, and whitelist-only PC commands.
Binds 127.0.0.1 by default (USB via `adb reverse`). LAN mode needs
COMMAND_STATION_LAN=1 and still requires the pairing PIN for control.
No public ports, no arbitrary commands, audit log for every control call.
"""
import hmac, json, mimetypes, os, secrets, shutil, subprocess, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse, parse_qs, unquote

ROOT = Path(__file__).resolve().parent.parent
UI = ROOT / "index.html"
STATE = Path(os.environ.get("COMMAND_STATION_STATE", Path.home() / ".gerry-command-station"))
STATE.mkdir(parents=True, exist_ok=True)
PIN_FILE, AUDIT = STATE / "pairing-pin.txt", STATE / "audit.log"
PHOTOS = Path(os.environ.get("COMMAND_STATION_PHOTOS", Path.home() / "Pictures" / "PhoneBox"))
DRY = os.environ.get("COMMAND_STATION_DRY_RUN") == "1"
IMG = {".jpg", ".jpeg", ".png", ".webp", ".gif"}

if not PIN_FILE.exists():
    PIN_FILE.write_text(f"{secrets.randbelow(900000)+100000}\n", encoding="utf-8")
    try: os.chmod(PIN_FILE, 0o600)
    except OSError: pass
PIN = PIN_FILE.read_text(encoding="utf-8").strip()

ALLOWED = {
    "lock": ["rundll32.exe", "user32.dll,LockWorkStation"],
    "shutdown": ["shutdown", "/s", "/t", "30"],
    "restart": ["shutdown", "/r", "/t", "30"],
    "cancel_shutdown": ["shutdown", "/a"],
}
CRITICAL = {"shutdown", "restart"}
_fails = []  # timestamps, brute-force brake

def audit(event, detail=""):
    with AUDIT.open("a", encoding="utf-8") as f:
        f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} {event} {detail}\n")

def metrics():
    m = {"time": time.strftime("%H:%M"), "cpu_pct": None, "cpu_temp": None,
         "gpu_temp": None, "fps": None, "ram_pct": None, "disk_pct": None,
         "net_down_mbps": None, "net_up_mbps": None, "source": "stdlib"}
    try:
        total, used, _ = shutil.disk_usage(Path.home().anchor or "/")
        m["disk_pct"] = round(used / total * 100, 1)
    except OSError: pass
    try:
        import psutil
        m["source"] = "psutil"
        m["cpu_pct"] = psutil.cpu_percent(interval=0.2)
        m["ram_pct"] = psutil.virtual_memory().percent
        n = psutil.net_io_counters()
        m["_net"] = [n.bytes_recv, n.bytes_sent, time.time()]
        prev = getattr(metrics, "_prev", None)
        if prev:
            dt = max(m["_net"][2] - prev[2], 0.001)
            m["net_down_mbps"] = round((m["_net"][0]-prev[0]) * 8 / dt / 1e6, 2)
            m["net_up_mbps"] = round((m["_net"][1]-prev[1]) * 8 / dt / 1e6, 2)
        metrics._prev = m.pop("_net")
    except Exception: pass
    # LibreHardwareMonitor local JSON (only if Gerry enables its web server)
    try:
        import urllib.request
        with urllib.request.urlopen("http://127.0.0.1:8085/data.json", timeout=0.4) as r:
            raw = r.read().decode("utf-8", "ignore")
        for key, label in (("cpu_temp", "CPU Package"), ("gpu_temp", "GPU Core")):
            i = raw.find(label)
            if i >= 0:
                seg = raw[i:i+400]
                for tok in seg.replace('"', " ").split():
                    try:
                        v = float(tok.replace(",", ".").rstrip("°C"))
                        if 0 < v < 130: m[key] = v; break
                    except ValueError: continue
    except Exception: pass
    return m

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send_json(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        u = urlparse(self.path)
        if u.path in ("/", "/index.html"):
            body = UI.read_bytes()
            self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store"); self.end_headers(); self.wfile.write(body)
        elif u.path == "/metrics.json":
            self.send_json(200, metrics())
        elif u.path == "/photos.json":
            names = sorted(p.name for p in PHOTOS.glob("*") if p.suffix.lower() in IMG) if PHOTOS.exists() else []
            self.send_json(200, {"folder": str(PHOTOS), "photos": names})
        elif u.path == "/photo":
            name = Path(unquote(parse_qs(u.query).get("name", [""])[0])).name
            p = PHOTOS / name
            if name and p.suffix.lower() in IMG and p.is_file():
                body = p.read_bytes()
                self.send_response(200)
                self.send_header("Content-Type", mimetypes.guess_type(name)[0] or "image/jpeg")
                self.end_headers(); self.wfile.write(body)
            else: self.send_json(404, {"error": "foto no encontrada"})
        elif u.path == "/health":
            self.send_json(200, {"ok": True, "dry_run": DRY, "photos_folder": str(PHOTOS)})
        else: self.send_json(404, {"error": "no existe"})
    def do_POST(self):
        if urlparse(self.path).path != "/control":
            return self.send_json(404, {"error": "no existe"})
        now = time.time()
        _fails[:] = [t for t in _fails if now - t < 300]
        if len(_fails) >= 5:
            audit("control.blocked", self.client_address[0])
            return self.send_json(429, {"error": "demasiados intentos, espera 5 min"})
        if not hmac.compare_digest(self.headers.get("X-Command-Pin", ""), PIN):
            _fails.append(now); audit("control.bad_pin", self.client_address[0])
            return self.send_json(401, {"error": "PIN incorrecto"})
        try:
            data = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        except Exception:
            return self.send_json(400, {"error": "JSON inválido"})
        cmd = data.get("command", "")
        if cmd not in ALLOWED:
            audit("control.rejected", cmd); return self.send_json(403, {"error": "comando no autorizado"})
        if cmd in CRITICAL and data.get("confirm") is not True:
            return self.send_json(409, {"error": "requiere confirmación en pantalla"})
        audit("control.run" + ("(dry)" if DRY else ""), cmd)
        if not DRY:
            subprocess.Popen(ALLOWED[cmd], shell=False)
        self.send_json(200, {"ok": True, "command": cmd, "dry_run": DRY})

if __name__ == "__main__":
    host = "0.0.0.0" if os.environ.get("COMMAND_STATION_LAN") == "1" else "127.0.0.1"
    print(f"Command Station en http://{host}:8766  PIN de emparejamiento en {PIN_FILE}")
    print(f"Fotos: {PHOTOS} (créala y mete imágenes; se cambian solas)")
    ThreadingHTTPServer((host, 8766), H).serve_forever()
