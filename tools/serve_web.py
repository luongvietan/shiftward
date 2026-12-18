#!/usr/bin/env python3
"""Persistent local HTTP server for SHIFTWARD WebGL2 build (http://127.0.0.1:8788)."""
import http.server
import os
import sys

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8788
WEB_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "builds", "web")


class ShiftwardWebHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


class ReusableThreadingHTTPServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True


if __name__ == "__main__":
    print(f"[SHIFTWARD WEB] Serving {WEB_DIR} at http://127.0.0.1:{PORT}/", flush=True)
    server = ReusableThreadingHTTPServer(("127.0.0.1", PORT), ShiftwardWebHandler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
