"""Tiny HTTP service used to exercise the platform.

Endpoints:
  /          JSON with the running version and pod name
  /healthz   liveness probe
  /readyz    readiness probe
  /metrics   Prometheus metrics (request counter per path and status)

Standard library only, so the image stays small and has few dependencies to patch.
"""

import json
import os
import signal
import socket
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = os.environ.get("APP_VERSION", "dev")
PORT = int(os.environ.get("PORT", "8080"))

_lock = threading.Lock()
_requests = {}  # (path, status) -> count


def record(path, status):
    key = (path if path in ("/", "/healthz", "/readyz", "/metrics") else "other", status)
    with _lock:
        _requests[key] = _requests.get(key, 0) + 1


def render_metrics():
    lines = [
        "# HELP demo_app_http_requests_total HTTP requests handled, by path and status.",
        "# TYPE demo_app_http_requests_total counter",
    ]
    with _lock:
        for (path, status), count in sorted(_requests.items()):
            lines.append(f'demo_app_http_requests_total{{path="{path}",status="{status}"}} {count}')
    lines += [
        "# HELP demo_app_info Version of the running build.",
        "# TYPE demo_app_info gauge",
        f'demo_app_info{{version="{VERSION}"}} 1',
    ]
    return "\n".join(lines) + "\n"


class Handler(BaseHTTPRequestHandler):
    server_version = "demo-app"

    def _send(self, status, body, content_type):
        data = body.encode()
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)
        record(self.path, status)

    def do_GET(self):
        if self.path == "/":
            payload = {"service": "demo-app", "version": VERSION, "pod": socket.gethostname()}
            self._send(200, json.dumps(payload) + "\n", "application/json")
        elif self.path in ("/healthz", "/readyz"):
            self._send(200, "ok\n", "text/plain")
        elif self.path == "/metrics":
            self._send(200, render_metrics(), "text/plain; version=0.0.4")
        else:
            self._send(404, "not found\n", "text/plain")

    def log_message(self, fmt, *args):
        # One line per request on stdout, picked up by the container runtime.
        print(f"{self.address_string()} {fmt % args}", flush=True)


def make_server(port=PORT):
    return ThreadingHTTPServer(("0.0.0.0", port), Handler)


def main():
    server = make_server()
    # Kubernetes sends SIGTERM on rollout: stop cleanly so in-flight requests finish.
    signal.signal(signal.SIGTERM, lambda *_: threading.Thread(target=server.shutdown).start())
    print(f"demo-app {VERSION} listening on :{PORT}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
