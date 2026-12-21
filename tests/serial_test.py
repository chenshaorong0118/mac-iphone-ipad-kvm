import ctypes
import os
import pty
import threading

lib = ctypes.CDLL("build/serial.dylib")
master, slave = pty.openpty()
fd = lib.kvm_open(os.ttyname(slave).encode())
assert fd >= 0
os.close(slave)


def emulate():
    for cmd, status in [(b"mt 1 9 20", b"[OK] mt"), (b"lift", b"[ERR] BLE")]:
        line = os.read(master, 512)
        assert line[:2] == b"\x18@" and line[35:] == cmd + b"\n", line
        os.write(master, b"[OK] ignored\n" + line[1:35] + status + b"\r\n")


thread = threading.Thread(target=emulate, daemon=True)
thread.start()
assert lib.kvm_send(fd, b"mt 1 9 20") == 0
assert lib.kvm_send(fd, b"lift") == -2
assert lib.kvm_send(fd, b"w:bad\nhome") == -1
assert lib.kvm_send(fd, b"home") == -1
thread.join(1)
assert not thread.is_alive()
os.close(fd)
os.close(master)
print("Pseudo-terminal passed")
