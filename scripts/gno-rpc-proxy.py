#!/usr/bin/env python3
"""Local plain-HTTP reverse proxy for gnokey -> Onyx RPC.

Why: gnokey's tm2 client does not use the VM's egress CONNECT proxy, so
direct TLS to rpc.onyx.testnets.gno.land:443 fails. This proxy listens on
plain HTTP at 127.0.0.1:26657 (gnokey's default remote) and forwards each
request to the real RPC over HTTPS via the egress proxy from the
environment (HTTPS_PROXY, credentials rotate per process — read fresh).

Usage:
  python3 gno-rpc-proxy.py [listen_port] [upstream]
  Defaults: port 26657, upstream https://rpc.onyx.testnets.gno.land:443
  Then: gnokey query ... -remote 127.0.0.1:26657
"""
import http.client
import json
import os
import sys
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LISTEN_PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 26657
UPSTREAM = sys.argv[2] if len(sys.argv) > 2 else "https://rpc.onyx.testnets.gno.land:443"

_up = urllib.parse.urlparse(UPSTREAM)
UP_HOST, UP_PORT = _up.hostname, _up.port or 443


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def _forward(self, method):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length else None
        # The egress proxy credentials rotate; retry a few times so a
        # single stale-auth/failed CONNECT does not fail the whole call.
        last_exc = None
        for attempt in range(3):
            try:
                status, headers, data = self._forward_once(method, body)
                self.send_response(status)
                for k in ("Content-Type", "Content-Length"):
                    v = headers.get(k)
                    if v:
                        self.send_header(k, v)
                self.end_headers()
                self.wfile.write(data)
                return
            except urllib.error.HTTPError as e:
                data = e.read()
                self.send_response(e.code)
                self.send_header("Content-Type", e.headers.get("Content-Type", "application/json"))
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
            except Exception as e:  # noqa: BLE001 - retry, then 502
                last_exc = e
                sys.stderr.write(f"proxy: attempt {attempt + 1} failed: {e!r}\n")
        payload = json.dumps({"error": str(last_exc)}).encode()
        self.send_response(502)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def _forward_once(self, method, body):
        # Build an opener that honors the environment proxy (with auth).
        # NOTE: os.environ is fixed at process start; if the egress
        # credentials rotate, restart this proxy to pick up fresh ones.
        opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({
                "http": os.environ.get("HTTP_PROXY", ""),
                "https": os.environ.get("HTTPS_PROXY", ""),
            })
        )
        url = f"{UPSTREAM}{self.path}"
        req = urllib.request.Request(url, data=body, method=method)
        ctype = self.headers.get("Content-Type")
        if ctype:
            req.add_header("Content-Type", ctype)
        with opener.open(req, timeout=60) as resp:
            return resp.status, resp.headers, resp.read()

    def do_GET(self):
        self._forward("GET")

    def do_POST(self):
        self._forward("POST")

    def log_message(self, fmt, *args):  # keep stdout clean-ish
        sys.stderr.write("proxy: %s - %s\n" % (self.address_string(), fmt % args))


if __name__ == "__main__":
    srv = ThreadingHTTPServer(("127.0.0.1", LISTEN_PORT), Handler)
    sys.stderr.write(f"proxy: listening 127.0.0.1:{LISTEN_PORT} -> {UPSTREAM}\n")
    srv.serve_forever()
