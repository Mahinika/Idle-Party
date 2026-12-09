"""Serve finished clips on localhost so a browser upload page can pick them up.

YouTube Studio and TikTok Studio take files through a native file dialog,
which browser automation cannot drive. With this running, a script in the
upload page fetches http://127.0.0.1:8765/<clip>.mp4, wraps it in a File and
hands it to the page's file input.

    py -3 tool/shorts/serve_clips.py            # serves tool/out/shorts/review
    py -3 tool/shorts/serve_clips.py --dir PATH --port 8765

Binds 127.0.0.1 only. Only .mp4 and .png files in that one folder are served
(no subfolders), and only to the two upload sites.
"""

from __future__ import annotations

import argparse
import http.server
from pathlib import Path

import shorts_lib as L

ALLOWED_ORIGINS = {
    "https://studio.youtube.com",
    "https://www.youtube.com",
    "https://www.tiktok.com",
}


def handler_for(root: Path):
    class H(http.server.BaseHTTPRequestHandler):
        def _cors(self):
            origin = self.headers.get("Origin", "")
            if origin in ALLOWED_ORIGINS:
                self.send_header("Access-Control-Allow-Origin", origin)
                self.send_header("Access-Control-Allow-Private-Network", "true")
                self.send_header("Access-Control-Allow-Methods", "GET")
                self.send_header("Vary", "Origin")

        def do_OPTIONS(self):
            self.send_response(204)
            self._cors()
            self.end_headers()

        def do_GET(self):
            name = self.path.lstrip("/").split("?")[0]
            if name == "":
                files = sorted(p.name for p in root.iterdir()
                               if p.suffix in (".mp4", ".png"))
                body = "\n".join(files).encode()
                ctype = "text/plain"
            else:
                p = root / name
                if ("/" in name or "\\" in name or ".." in name
                        or p.suffix not in (".mp4", ".png") or not p.is_file()):
                    self.send_response(404)
                    self._cors()
                    self.end_headers()
                    return
                body = p.read_bytes()
                ctype = "video/mp4" if p.suffix == ".mp4" else "image/png"
            self.send_response(200)
            self._cors()
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    return H


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dir", type=Path, default=L.OUT / "review")
    ap.add_argument("--port", type=int, default=8765)
    a = ap.parse_args()
    root = a.dir.resolve()
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", a.port), handler_for(root))
    print(f"serving {root} on http://127.0.0.1:{a.port}/")
    srv.serve_forever()


if __name__ == "__main__":
    main()
