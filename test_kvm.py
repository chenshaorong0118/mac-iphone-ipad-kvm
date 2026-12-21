import http.client
import io
import json
import threading
import time
import unittest
import kvm


class Port:
    def __init__(self):
        self.writes = []

    def write(self, data):
        self.writes.append(data)

    def readline(self):
        return self.writes[-1][1:35] + b"[OK] mt\n"


class Tests(unittest.TestCase):
    def test_limits(self):
        for value in ([[0,1,2]]*2, [[0,1,2]]*6, [[False,1,1]], [[5,1,2]],
                      [[0,-1,2]], [[0,10001,1]], [[0,0.5,1]], [[0,1]]):
            with self.assertRaises(ValueError):
                kvm.command(dict(points=value))
        for text in ["home\nlift", "\x18", "a"*129, ""]:
            with self.assertRaises(ValueError):
                kvm.command(dict(text=text))
        self.assertEqual(kvm.command(dict(text="输入🙂")), "w:输入🙂")
        self.assertEqual(kvm.command(dict(orient=2)), "orient 2")

    def test_frames(self):
        kvm.capture(io.BytesIO(b"x\xff\xd8old\xff\xd9\xff\xd8new\xff\xd9\xff\xd8"), self)
        self.assertEqual(self.frame[1], b"\xff\xd8new\xff\xd9")

    def test_input(self):
        port = Port()
        h = kvm.server(port, False, 0)
        self.addCleanup(h.server_close)
        with self.subTest('http'):
            threading.Thread(target=h.serve_forever, daemon=True).start()
            self.addCleanup(h.shutdown)
            h.frame = (time.monotonic(), b"test")
            def post(points, origin="http://"+h.host, stamp=h.frame[0]):
                c = http.client.HTTPConnection(h.host)
                c.request("POST", "/input", json.dumps(dict(points=points)),
                          {"Origin": origin, "X-KVM": h.token, "X-Frame": str(stamp)})
                r = c.getresponse()
                r.read()
                c.close()
                return r.status
            p = [[i, i*1000, 10000] for i in range(5)]
            self.assertEqual(post(p, "https://example.org"), 403)
            self.assertEqual(post(p, stamp=0), 400)
            self.assertFalse(port.writes)
            for frame in [p, p[3:], p[4:], []]:
                self.assertEqual(post(frame), 200)
            self.assertEqual(port.writes[-2][35:], b"mt 4 4000 10000\n")
            self.assertEqual(port.writes[-1][35:], b"lift\n")
