#!/usr/bin/env bash
set -euo pipefail

DIR="${1:-${HOME}/Downloads}"
PORT="${2:-8888}"
mkdir -p "$DIR"

LAN_IP="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") print $(i+1)}' | head -n1 || true)"
TS_IP="$(/home/dan/.local/bin/tailscale ip -4 2>/dev/null | head -n1 || true)"

echo "=== AirDrop HTTP Share ($DIR) ==="
[[ -n "$LAN_IP" ]] && echo "LAN:       http://${LAN_IP}:${PORT}"
[[ -n "$TS_IP"  ]] && echo "Tailscale: http://${TS_IP}:${PORT}"
echo "Local:     http://localhost:${PORT}"
echo "Press Ctrl+C to stop."

python3 - "$DIR" "$PORT" << 'PY'
import html, os, sys, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.abspath(sys.argv[1])
PORT = int(sys.argv[2])

class AirDropHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        rel = urllib.parse.unquote(self.path.split("?", 1)[0]).lstrip("/")
        target = os.path.abspath(os.path.join(ROOT, rel))
        if not target.startswith(ROOT):
            self.send_error(403); return
        if os.path.isfile(target):
            self.send_response(200)
            self.send_header("Content-Disposition", f'attachment; filename="{os.path.basename(target)}"')
            self.send_header("Content-Length", str(os.path.getsize(target)))
            self.end_headers()
            with open(target, "rb") as f:
                while chunk := f.read(65536):
                    self.wfile.write(chunk)
            return
        if not os.path.isdir(target):
            self.send_error(404); return
        items = sorted(os.listdir(target))
        rows = []
        for name in items:
            full = os.path.join(target, name)
            href = urllib.parse.quote(os.path.join("/", rel, name))
            tag = "/" if os.path.isdir(full) else ""
            rows.append(f'<li><a href="{href}">{html.escape(name)}{tag}</a></li>')
        page = f"""<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <title>AirDrop - {html.escape(ROOT)}</title>
        <style>body{{font-family:system-ui;background:#0f172a;color:#e2e8f0;max-width:680px;margin:2rem auto;padding:0 1rem}}
        a{{color:#60a5fa;text-decoration:none}} li{{margin:.4rem 0}} form{{margin:1.2rem 0;padding:1rem;background:#1e293b;border-radius:10px}}</style></head>
        <body><h2>AirDrop Share: {html.escape(ROOT)}</h2>
        <form method="POST" enctype="multipart/form-data">
        <input type="file" name="file" required> <button type="submit">Send File</button></form>
        <ul>{"".join(rows)}</ul></body></html>""".encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(page)))
        self.end_headers()
        self.wfile.write(page)

    def do_POST(self):
        ctype = self.headers.get("Content-Type", "")
        if "boundary=" not in ctype:
            self.send_error(400); return
        boundary = ctype.split("boundary=")[-1].strip().encode()
        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length)
        parts = body.split(b"--" + boundary)
        saved = 0
        for p in parts:
            if b"filename=\"" not in p:
                continue
            head, _, data = p.partition(b"\r\n\r\n")
            if not data:
                continue
            data = data.rsplit(b"\r\n", 1)[0]
            fn_part = head.decode("utf-8", errors="ignore").split('filename="')[1].split('"')[0]
            fn = os.path.basename(fn_part)
            if fn:
                with open(os.path.join(ROOT, fn), "wb") as out:
                    out.write(data)
                saved += 1
        self.send_response(303)
        self.send_header("Location", "/")
        self.end_headers()

ThreadingHTTPServer(("0.0.0.0", PORT), AirDropHandler).serve_forever()
PY
