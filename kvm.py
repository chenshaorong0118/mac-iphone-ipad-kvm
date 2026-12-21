# SPDX-License-Identifier: AGPL-3.0-or-later
import argparse
import json
import os
from pathlib import Path
import secrets
import signal
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = Path(__file__).resolve().parent
KEYS = dict(home="home", back="back", enter="key 00 28", delete="key 00 2a",
            space="key 00 2c", lift="lift")


def command(data):
    if type(data) is not dict or len(data) != 1:
        raise ValueError
    k, v = next(iter(data.items()))
    if k == "key" and isinstance(v, str) and v in KEYS:
        return KEYS[v]
    if k == "orient" and type(v) is int and 0 <= v <= 3:
        return f"orient {v}"
    if k == "text" and isinstance(v, str) and 0 < len(v.encode()) <= 128 and v.isprintable():
        return "w:" + v
    if k != "points" or type(v) is not list or len(v) > 5:
        raise ValueError
    if not v:
        return "lift"
    seen = set()
    for pt in v:
        if type(pt) is not list or len(pt) != 3 or any(type(i) is not int for i in pt):
            raise ValueError
        i, x, y = pt
        if i in seen or not (0 <= i < 5 and 0 <= x <= 10000 and 0 <= y <= 10000):
            raise ValueError
        seen.add(i)
    return "mt " + " ".join(str(n) for pt in v for n in pt)


def send(port, cmd):
    if port is None:
        return
    tag = b"@" + secrets.token_hex(16).encode() + b" "
    port.write(b"\x18" + tag + cmd.encode() + b"\n")
    deadline = time.monotonic() + (6 if cmd.startswith("w:") else .8)
    while time.monotonic() < deadline:
        line = port.readline()
        if line.startswith(tag):
            if line[len(tag):].startswith(b"[OK]"):
                return
            raise ValueError(line[len(tag):].decode(errors="replace").strip())
    raise ValueError("串口无响应")


def capture(pipe, hub):
    buf = bytearray()
    while block := pipe.read(65536):
        buf.extend(block)
        while True:
            start = buf.find(b"\xff\xd8")
            end = buf.find(b"\xff\xd9", start + 2)
            if start < 0 or end < 0:
                if len(buf) > 12_000_000:
                    del buf[:-1]
                break
            hub.frame = (time.monotonic(), bytes(buf[start:end + 2]))
            del buf[:end + 2]


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def reply(self, body, mime="text/plain", status=200, stamp=None):
        self.send_response(status)
        self.send_header("Content-Type", mime + ("; charset=utf-8" if mime.startswith("text") else ""))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Content-Length", str(len(body)))
        if stamp:
            self.send_header("X-Frame", str(stamp))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        h = self.server
        if self.headers.get("Host") != h.host:
            return self.send_error(403)
        if self.path == "/":
            html = (ROOT / "index.html").read_bytes()
            return self.reply(html.replace(b"__TOKEN__", h.token.encode()).replace(
                b"__DEMO__", str(h.demo).lower().encode()), "text/html")
        if self.path == "/app.js":
            return self.reply((ROOT / "app.js").read_bytes(), "text/javascript")
        if self.path == "/frame":
            if self.headers.get("X-KVM") != h.token:
                return self.send_error(403)
            stamp, data = h.frame
            if time.monotonic() - stamp < 1:
                return self.reply(data, "image/jpeg", stamp=stamp)
            return self.reply(b"", status=503)
        self.send_error(404)

    def do_POST(self):
        h = self.server
        if (self.path != "/input" or self.headers.get("Host") != h.host or
                self.headers.get("Origin") != "http://" + h.host or
                self.headers.get("X-KVM") != h.token):
            return self.send_error(403)
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 2048:
                return self.send_error(400)
            cmd = command(json.loads(self.rfile.read(size)))
            with h.lock:
                if not h.demo and cmd != "lift":
                    stamp = float(self.headers.get("X-Frame", "0"))
                    if not 0 <= time.monotonic() - stamp < 1 or stamp > h.frame[0]:
                        raise ValueError("镜像已过期")
                send(h.port, cmd)
            self.reply((cmd if h.demo and not cmd.startswith("w:") else "OK").encode())
        except (ValueError, OSError, RecursionError) as exc:
            self.reply((str(exc) or "输入无效").encode(), status=400)


def server(port, demo, number):
    h = ThreadingHTTPServer(("127.0.0.1", number), Handler)
    h.host = "127.0.0.1:" + str(h.server_port)
    h.demo, h.port, h.lock = demo, port, threading.Lock()
    h.frame, h.token = (0, b""), secrets.token_hex(24)
    return h


def main():
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    signal.signal(signal.SIGINT, signal.default_int_handler)
    p = argparse.ArgumentParser()
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--demo", action="store_true")
    mode.add_argument("--serial")
    p.add_argument("--port", type=int, default=18765)
    args = p.parse_args()
    port = proc = None
    if args.serial:
        import serial
        port = serial.Serial(args.serial, 115200, timeout=.15, write_timeout=.5, exclusive=True)
    with server(port, args.demo, args.port) as h:
        try:
            if port:
                r, w = os.pipe()
                sink = f"videoconvert ! jpegenc quality=82 ! fdsink fd={w} sync=false"
                try:
                    proc = subprocess.Popen(["uxplay", "-n", "MacKVM", "-nh", "-avdec",
                                             "-vsync", "no", "-vs", sink, "-as", "0"],
                                            pass_fds=(w,))
                finally:
                    os.close(w)
                threading.Thread(target=capture, args=(os.fdopen(r, "rb", 0), h), daemon=True).start()
                time.sleep(1)
                if proc.poll() is not None:
                    raise SystemExit("UxPlay 启动失败")
                send(port, "orient 0")
            print("http://" + h.host, flush=True)
            h.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            if proc:
                proc.terminate()
                proc.wait()
            if port:
                try:
                    with h.lock:
                        send(port, "lift")
                finally:
                    port.close()


if __name__ == "__main__":
    main()
