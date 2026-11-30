"""RoStation local Director workspace. Run with Python 3.10+; no packages needed.

Keys exist only in this process, unless supplied by the user's own environment.
The companion is deliberately loopback-only; it is not a public web server.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import secrets
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit
import webbrowser

ROOT = Path(__file__).resolve().parent.parent
WEB = Path(__file__).resolve().parent / "web"
MAX_BODY = 1_048_576


class WorkspaceServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = False

    def __init__(self, port: int = 8766):
        self.token = secrets.token_urlsafe(32)
        self.api_key = os.environ.get("OPENAI_API_KEY", "").strip()
        self.api_lock = threading.Lock()
        super().__init__(("127.0.0.1", port), WorkspaceHandler)
        self.origin = f"http://127.0.0.1:{self.server_port}"

    def server_close(self):
        self.api_key = ""
        super().server_close()


class WorkspaceHandler(BaseHTTPRequestHandler):
    server_version = "RoStation/1.0"

    def log_message(self, *_args):
        # Requests, prompts, API responses, and credentials are never logged.
        pass

    def _send(self, status, body, content_type="application/json; charset=utf-8"):
        if not isinstance(body, bytes):
            body = json.dumps(body, ensure_ascii=False, allow_nan=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Security-Policy", "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'")
        try:
            self.end_headers()
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            # Closing the browser during a long API request is not a server
            # failure and must not produce an exception traceback.
            pass

    def _host_ok(self):
        return self.headers.get("Host") == self.server.origin.removeprefix("http://")

    def _authorize(self):
        if not self._host_ok():
            self._send(403, {"error": "Open the exact 127.0.0.1 address printed by RoStation."})
            return False
        origin = self.headers.get("Origin")
        if origin is not None and origin != self.server.origin:
            self._send(403, {"error": "Cross-origin requests are not allowed."})
            return False
        supplied = self.headers.get("X-RoStation-Token", "")
        if not supplied.isascii() or not secrets.compare_digest(supplied, self.server.token):
            self._send(403, {"error": "Workspace session expired. Reload this page."})
            return False
        return True

    def do_GET(self):
        if not self._host_ok():
            self._send(403, {"error": "Invalid local workspace address."})
            return
        route = urlsplit(self.path).path
        assets = {"/": ("index.html", "text/html; charset=utf-8"),
                  "/app.js": ("app.js", "text/javascript; charset=utf-8"),
                  "/app.css": ("app.css", "text/css; charset=utf-8")}
        if route in assets:
            name, mime = assets[route]
            data = (WEB / name).read_bytes()
            if route == "/":
                data = data.replace(b"__WORKSPACE_TOKEN__", self.server.token.encode("ascii"))
            self._send(200, data, mime)
        elif route == "/api/status":
            if self._authorize():
                self._send(200, {"version": "1.0.0", "key_present": bool(self.server.api_key),
                                 "default_model": "gpt-6.2-sol"})
        elif route == "/api/examples":
            if self._authorize():
                examples = {key: json.loads((ROOT / "examples" / name).read_text(encoding="utf-8"))
                            for key, name in (("world", "world-demo.json"),
                                              ("plan", "director-demo.json"),
                                              ("rig", "rig-example.json"))}
                self._send(200, examples)
        else:
            self._send(404, {"error": "Not found."})

    def do_POST(self):
        if not self._authorize():
            return
        if self.headers.get("Content-Type", "").split(";")[0].strip() != "application/json":
            self._send(415, {"error": "Expected application/json."})
            return
        try:
            length = int(self.headers.get("Content-Length", "-1"))
        except ValueError:
            length = -1
        if not 0 < length <= MAX_BODY or self.headers.get("Transfer-Encoding"):
            self._send(413, {"error": "Request must be a JSON object under 1 MiB."})
            return
        try:
            body = json.loads(self.rfile.read(length), parse_constant=lambda _: (_ for _ in ()).throw(ValueError("Invalid JSON number")))
            if not isinstance(body, dict):
                raise ValueError("Expected a JSON object")
            result = self._action(urlsplit(self.path).path, body)
            self._send(200, {"ok": True, "result": result})
        except (json.JSONDecodeError, UnicodeError):
            self._send(400, {"error": "JSON could not be read. Check the exported file."})
        except BusyError:
            self._send(409, {"error": "A generation is already running. Wait for it to finish."})
        except LookupError:
            self._send(404, {"error": "Unknown action or missing input field."})
        except (ValueError, RuntimeError) as exc:
            # Validators and AI adapter supply controlled, actionable messages.
            message = str(exc)[:1000]
            if self.server.api_key:
                message = message.replace(self.server.api_key, "[redacted]")
            self._send(400, {"error": message})
        except Exception:
            self._send(500, {"error": "The workspace could not complete this action. Check the input and restart if needed."})

    def _action(self, route, body):
        if route == "/api/key":
            key = body.get("key", "")
            if not isinstance(key, str):
                raise ValueError("Enter an OpenAI API key.")
            key = key.strip()
            if not key.startswith("sk-") or not 16 <= len(key) <= 512 or any(ord(c) < 33 or ord(c) > 126 for c in key):
                raise ValueError("Check the API key format. Its value is never displayed.")
            self.server.api_key = key
            return {"key_present": True}
        if route == "/api/key/clear":
            self.server.api_key = ""
            return {"key_present": False}
        if route == "/api/world/simulate":
            from scenario import simulate_scenario
            return simulate_scenario(body["world"], body.get("disabled", []))
        if route == "/api/world/resilience":
            from scenario import rank_single_failures
            return rank_single_failures(body["world"])
        if route == "/api/director/rehearse":
            from director import rehearse_director
            return rehearse_director(body["world"], body["plan"])
        if route in ("/api/ai/director", "/api/ai/motion"):
            if body.get("allow_api") is not True:
                raise ValueError("Confirm sending this prompt and export to OpenAI before generating.")
            key = self.server.api_key
            if not key:
                raise ValueError("Add your own API key in Connection first. Offline tools do not require one.")
            if not self.server.api_lock.acquire(blocking=False):
                raise BusyError()
            try:
                from ai_client import generate_director, generate_rig_motion
                model = body.get("model", "gpt-6.2-sol")
                if route == "/api/ai/director":
                    return generate_director(body["world"], body["prompt"], key, model)
                return generate_rig_motion(body["rig"], body["prompt"], key, model)
            finally:
                self.server.api_lock.release()
        raise LookupError()


class BusyError(Exception):
    pass


def main():
    parser = argparse.ArgumentParser(description="Open the private local RoStation Director workspace.")
    parser.add_argument("--port", type=int, default=8766)
    parser.add_argument("--no-browser", action="store_true")
    args = parser.parse_args()
    if not 0 <= args.port <= 65535:
        parser.error("port must be between 0 and 65535")
    with WorkspaceServer(args.port) as server:
        print(f"RoStation v1.0.0: {server.origin}", flush=True)
        print("Local workspace. Press Ctrl+C to stop. API keys are kept in memory only.", flush=True)
        if not args.no_browser:
            webbrowser.open(server.origin)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
