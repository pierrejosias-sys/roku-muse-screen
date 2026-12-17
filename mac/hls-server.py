#!/usr/bin/env python3
"""Token-gated Muse Roku server: HLS + board/status/vote JSON + vote images.
Only /<token>/... paths. LAN only when --lan. Token never logged.

Remote (hotel/family) instance: run a SECOND copy bound to 127.0.0.1 with
--watch-only --idle-exit-minutes 30 --max-minutes 240 and point ONE public
HTTPS tunnel (Tailscale Funnel) at that port only. Watch-only removes the
/control route entirely, so the public path can never click the Mac.
See mac/remote-on.sh / mac/remote-off.sh."""
import argparse, json, os, re, socket, subprocess, threading, time
from urllib.parse import urlparse, parse_qs
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

def load_json(p, default=None):
    try: return json.loads(Path(p).read_text())
    except Exception: return default

def board_lines():
    d = load_json("board-data.json", {}) or {}
    panels = load_json("panels.json", {}) or {}
    lines = ["Generated: %s" % d.get("generated_at","unknown")]
    for k in ("persona","battery","wifi","relay","mac","miner","utility","gallery_store","projects","calendar"):
        v = d.get(k) or panels.get(k)
        if v is not None:
            s = json.dumps(v)[:220]
            lines.append("%s: %s" % (k.upper(), s))
    if len(lines) < 3: lines.append("Board data file present but sparse - check Dashboard refresh.")
    return lines[:14]

def status_lines():
    lines = []
    try: lines.append("Mac uptime: " + subprocess.check_output(["uptime"], text=True).strip())
    except Exception: pass
    try:
        df = subprocess.check_output(["df","-h","/"], text=True).splitlines()[-1].split()
        lines.append("Mac disk: %s free of %s (%s used)" % (df[3], df[1], df[4]))
    except Exception: pass
    votes = load_json("votes.json", []) or []
    from collections import Counter
    c = Counter((v.get("voter"), v.get("vote")) for v in votes if isinstance(v, dict))
    lines.append("Votes: Reviewer B like %d / no %d - Reviewer A like %d / no %d" % (
        c[("Reviewer B","like")], c[("Reviewer B","no")], c[("Reviewer A","like")], c[("Reviewer A","no")]))
    d = load_json("board-data.json", {}) or {}
    for k in ("utility","miner"):
        if d.get(k): lines.append("%s: %s" % (k.upper(), json.dumps(d[k])[:220]))
    lines.append("Streamer: LAN :8917 full control; remote tunnel watch-only when on")
    lines.append("Time: " + time.strftime("%Y-%m-%d %H:%M:%S"))
    return lines

def vote_items():
    items = load_json("gallery.json", []) or []
    out = []
    for it in items:
        imgs = it.get("imgs") or []
        if not imgs: continue
        name = Path(imgs[0]).stem + ".jpg"
        out.append({"name": it.get("name",""), "where": it.get("where",""),
                    "method": it.get("method",""), "img": "/img/" + name})
    return out

def vote_image(jpg_name):
    cache = Path("/tmp/roku-gallery-img"); cache.mkdir(exist_ok=True)
    dst = cache / jpg_name
    if dst.is_file(): return dst
    src = Path("gallery-img") / (Path(jpg_name).stem + ".webp")
    if not src.is_file(): return None
    r = subprocess.run(["sips","-s","format","jpeg","-Z","900",str(src),"--out",str(dst)],
                       capture_output=True, timeout=20)
    return dst if r.returncode == 0 and dst.is_file() else None

# ---- Roku remote -> Mac mouse (Quartz CGEvent) ----
_quartz = None
def quartz():
    global _quartz
    if _quartz is None:
        import Quartz
        _quartz = Quartz
    return _quartz

def ax_trusted():
    try:
        from ApplicationServices import AXIsProcessTrusted
        return bool(AXIsProcessTrusted())
    except Exception:
        pass
    try:
        import ctypes
        f = ctypes.CDLL("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices")
        return bool(f.AXIsProcessTrusted())
    except Exception:
        return None

def do_control(action, x1920, y1080):
    """Coords arrive in 1920x1080 overlay space; map to main display pixels."""
    Q = quartz()
    disp = Q.CGMainDisplayID()
    bounds = Q.CGDisplayBounds(disp)
    w, h = bounds.size.width, bounds.size.height
    x = bounds.origin.x + max(0.0, min(1919.0, x1920)) / 1920.0 * w
    y = bounds.origin.y + max(0.0, min(1079.0, y1080)) / 1080.0 * h
    pt = Q.CGPoint(x, y)
    def post(etype, button=Q.kCGMouseButtonLeft):
        ev = Q.CGEventCreateMouseEvent(None, etype, pt, button)
        Q.CGEventPost(Q.kCGHIDEventTap, ev)
    if action == "move":
        Q.CGWarpMouseCursorPosition(pt)
        post(Q.kCGEventMouseMoved)
    elif action in ("click", "rclick"):
        post(Q.kCGEventMouseMoved)
        if action == "click":
            post(Q.kCGEventLeftMouseDown); time.sleep(0.05); post(Q.kCGEventLeftMouseUp)
        else:
            post(Q.kCGEventRightMouseDown, Q.kCGMouseButtonRight)
            time.sleep(0.05)
            post(Q.kCGEventRightMouseUp, Q.kCGMouseButtonRight)
    elif action.startswith("scroll"):
        post(Q.kCGEventMouseMoved)
        dy = dx = 0
        if action in ("scrolldown", "scrollup"):
            dy = -240 if action == "scrolldown" else 240
        if action in ("scrollleft", "scrollright"):
            dx = 240 if action == "scrollright" else -240
        if action == "scrolldown" or action == "scrollup":
            pass
        # D-pad scroll keys arrive as scrollup/down/left/right; FF/RW reuse down/up big
        ev = Q.CGEventCreateScrollWheelEvent(None, Q.kCGScrollEventUnitPixel, 2, dy, dx)
        Q.CGEventPost(Q.kCGHIDEventTap, ev)
    else:
        return {"ok": False, "error": "unknown action"}
    time.sleep(0.06)
    loc = Q.CGEventGetLocation(Q.CGEventCreate(None))
    return {"ok": True, "action": action, "mac_x": round(loc.x), "mac_y": round(loc.y),
            "display": [int(w), int(h)], "ax_trusted": ax_trusted()}

def port_open(port):
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=0.4):
            return True
    except Exception:
        return False

def board_data():
    """Visual Dashboard board: structured cards, live fields computed per request."""
    d = load_json("board-data.json", {}) or {}
    panels = load_json("panels.json", {}) or {}
    now = time.localtime()
    # disk live
    disk_free = disk_pct = None
    try:
        parts = subprocess.check_output(["df", "-h", "/"], text=True).splitlines()[-1].split()
        disk_free = parts[3]; disk_pct = int(parts[4].rstrip("%")) / 100.0
    except Exception:
        pass
    votes = load_json("votes.json", []) or []
    from collections import Counter
    c = Counter((v.get("voter"), v.get("vote")) for v in votes if isinstance(v, dict))
    utility = d.get("utility") or {}
    mining = d.get("mining") or {}
    projects = d.get("projects") or {}
    checklist = (d.get("checklist") or {}).get("items") or []
    pending = [i.get("name", "") for i in checklist if not i.get("done")]
    store = panels.get("store") or (d.get("panels") or {}).get("store") or {}
    cal = panels.get("calendar") or {}
    events = cal.get("events") or []
    hr = mining.get("total_hashrate")
    cards = [
        {"heading": "UTILITY", "value": str(utility.get("balance", "?")),
         "subtext": "%s - %s days left (as of %s)" % (utility.get("alert", ""), utility.get("days_left", "?"), utility.get("as_of", "?")),
         "gauge": 0.04},
        {"heading": "MINER", "value": ("%s H/s" % hr) if hr else "?",
         "subtext": "pool total, as of %s" % mining.get("as_of", "?"),
         "gauge": min(1.0, (hr or 0) / 800.0)},
        {"heading": "MAC DISK", "value": ("%s free" % disk_free) if disk_free else "?",
         "subtext": "internal drive, live now", "gauge": disk_pct if disk_pct is not None else -1},
        {"heading": "TODAY", "value": ("%d events" % len(events)) if events else "Clear",
         "subtext": (events[0].get("title", "") if events else "nothing on main calendar")[:70],
         "gauge": -1},
        {"heading": "CHECKLIST", "value": "%d pending" % len(pending),
         "subtext": (pending[0] if pending else "all clear")[:70], "gauge": -1},
        {"heading": "PROJECTS", "value": str(projects.get("value", "?")),
         "subtext": "Store paid orders %s - Reviewer B %d like / Reviewer A %d like" % (
             store.get("paid_orders", "?"), c[("Reviewer B", "like")], c[("Reviewer A", "like")]),
         "gauge": -1},
    ]
    return {"clock": time.strftime("%I:%M %p", now).lstrip("0"),
            "dateLine": time.strftime("%A, %B %d", now),
            "fresh": "live %s - relay %s - comfy %s" % (
                time.strftime("%I:%M:%S %p", now).lstrip("0"),
                "up" if port_open(8787) else "down",
                "up" if port_open(8188) else "down"),
            "cards": cards,
            "lines": ["Dashboard - visual mode"]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", default=str(Path(__file__).parent / "stream"))
    ap.add_argument("--port", type=int, default=8917)
    ap.add_argument("--lan", action="store_true")
    ap.add_argument("--watch-only", action="store_true",
                    help="no /control route at all (public tunnel instance)")
    ap.add_argument("--idle-exit-minutes", type=float, default=0,
                    help="exit after N minutes with no authed request (0=off)")
    ap.add_argument("--max-minutes", type=float, default=0,
                    help="hard session cap: exit N minutes after start (0=off)")
    ap.add_argument("--token-file", default=str(Path(__file__).parent / ".token"))
    a = ap.parse_args()
    token = os.environ.get("MUSE_ROKU_TOKEN","").strip()
    if not token and Path(a.token_file).exists():
        token = Path(a.token_file).read_text().strip()
    if len(token) < 24: raise SystemExit("token missing/too short")
    root = Path(a.dir).resolve(); root.mkdir(parents=True, exist_ok=True)
    routes = r"live\.m3u8|seg\d+\.ts|board\.json|status\.json|vote\.json|img/[A-Za-z0-9_]+\.jpg"
    if not a.watch_only:
        routes += r"|control"
    pat = re.compile(r"^/" + re.escape(token) + r"/(" + routes + r")$")
    state = {"last_hit": time.time(), "started": time.time()}
    click_log = Path(__file__).parent / "control.log"
    class H(BaseHTTPRequestHandler):
        def send_bytes(self, data, ctype):
            self.send_response(200); self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control","no-store"); self.end_headers()
            self.wfile.write(data)
        def do_GET(self):
            m = pat.match(self.path.split("?")[0])
            if not m: self.send_response(404); self.end_headers(); return
            state["last_hit"] = time.time()
            rel = m.group(1)
            if rel == "board.json":
                return self.send_bytes(json.dumps(board_data()).encode(), "application/json")
            if rel == "control":
                q = parse_qs(urlparse(self.path).query)
                try:
                    with open(click_log, "a") as fh:
                        fh.write("%s %s from %s\n" % (
                            time.strftime("%Y-%m-%d %H:%M:%S"),
                            q.get("a", ["move"])[0], self.client_address[0]))
                except Exception:
                    pass
                try:
                    res = do_control(q.get("a", ["move"])[0],
                                     float(q.get("x", [960])[0]), float(q.get("y", [540])[0]))
                except Exception as e:
                    res = {"ok": False, "error": str(e)[:200], "ax_trusted": ax_trusted()}
                return self.send_bytes(json.dumps(res).encode(), "application/json")
            if rel == "status.json":
                return self.send_bytes(json.dumps({"lines": status_lines()}).encode(), "application/json")
            if rel == "vote.json":
                return self.send_bytes(json.dumps({"items": vote_items()}).encode(), "application/json")
            if rel.startswith("img/"):
                f = vote_image(Path(rel).name)
                if not f: self.send_response(404); self.end_headers(); return
                return self.send_bytes(f.read_bytes(), "image/jpeg")
            f = root / rel
            if not f.is_file(): self.send_response(404); self.end_headers(); return
            ctype = "application/vnd.apple.mpegurl" if f.suffix == ".m3u8" else "video/mp2t"
            self.send_bytes(f.read_bytes(), ctype)
        def log_message(self, fmt, *args):
            pass
    host = "0.0.0.0" if a.lan else "127.0.0.1"
    print(f"Muse Roku server {host}:{a.port} token-gated"
          f"{' watch-only' if a.watch_only else ''}", flush=True)
    if a.idle_exit_minutes or a.max_minutes:
        def watchdog():
            while True:
                time.sleep(20)
                now = time.time()
                if a.idle_exit_minutes and now - state["last_hit"] > a.idle_exit_minutes * 60:
                    print("idle exit", flush=True); os._exit(0)
                if a.max_minutes and now - state["started"] > a.max_minutes * 60:
                    print("max session exit", flush=True); os._exit(0)
        threading.Thread(target=watchdog, daemon=True).start()
    ThreadingHTTPServer((host, a.port), H).serve_forever()

if __name__ == "__main__":
    main()
