import http.server
import threading
import urllib.error
import urllib.request
from contextlib import contextmanager


ORIGIN = "https://chatgpt.com/backend-api/codex"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


class ResponsesRelay(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    allowed_paths = {"/responses", "/responses/compact"}

    def log_message(self, *_):
        pass

    def do_POST(self):
        if self.path not in self.allowed_paths:
            self.send_error(404)
            return
        if not self.headers.get("Authorization", "").startswith("Bearer "):
            self.send_error(401)
            return
        try:
            size = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_error(400)
            return
        if not 0 < size <= 32 * 1024 * 1024:
            self.send_error(413)
            return
        body = self.rfile.read(size)
        hop_headers = {"host", "connection", "transfer-encoding", "accept-encoding", "content-length",
                       "proxy-authorization", "proxy-connection", "upgrade", "te"}
        headers = {key: value for key, value in self.headers.items() if key.lower() not in hop_headers}
        request = urllib.request.Request(ORIGIN + self.path, data=body, headers=headers)
        opener = urllib.request.build_opener(NoRedirect)
        try:
            try:
                upstream = opener.open(request, timeout=100)
            except urllib.error.HTTPError as error:
                upstream = error
            with upstream:
                self.send_response(upstream.status)
                self.send_header("Content-Type", upstream.headers.get("Content-Type", "application/json"))
                self.send_header("Connection", "close")
                self.end_headers()
                self.close_connection = True
                while line := upstream.readline():
                    self.wfile.write(line)
                    self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            self.close_connection = True
        except (OSError, urllib.error.URLError):
            self.close_connection = True


@contextmanager
def relay():
    with http.server.ThreadingHTTPServer(("127.0.0.1", 0), ResponsesRelay) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join()
