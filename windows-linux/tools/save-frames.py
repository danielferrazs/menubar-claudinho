#!/usr/bin/env python3
"""Serve windows-linux/ e salva em src-tauri/tray/ os quadros que tools/tray-frames.html envia."""
import base64, http.server, os, re, sys, urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "src-tauri", "tray")

class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=ROOT, **k)

    def do_POST(self):
        q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        name = q.get("name", [""])[0]
        if not re.fullmatch(r"[a-z]+-\d\d\.png|frames\.json", name):
            self.send_error(400); return
        data = base64.b64decode(self.rfile.read(int(self.headers["Content-Length"])))
        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(data)
        self.send_response(200); self.end_headers()

    def log_message(self, *a):
        pass

port = int(sys.argv[1]) if len(sys.argv) > 1 else 5180
http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
