#!/usr/bin/env python3
"""Host side of the yadwOS clipboard: links the Wayland clipboard (wl-copy/wl-paste)
with yadwos-clipd inside the VM, over QEMU's virtio-serial socket.
usage: host-clip.py <socket>"""
import base64, os, select, socket, subprocess, sys, time

sock_path = sys.argv[1]
while True:                                    # wait for QEMU to create the socket
    try:
        s = socket.socket(socket.AF_UNIX)
        s.connect(sock_path)
        break
    except OSError:
        time.sleep(0.5)

def host_get():
    try:
        return subprocess.run(["wl-paste", "-n", "-t", "text"], capture_output=True, timeout=2).stdout
    except Exception:
        return b""

def host_set(data):
    subprocess.run(["wl-copy"], input=data, timeout=2)

last = host_get()
buf = b""
while True:
    r, _, _ = select.select([s], [], [], 0.7)
    if r:
        d = s.recv(1 << 20)
        if not d:
            break                              # QEMU closed
        buf += d
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            if line.startswith(b"C "):         # copied in yadwOS
                text = base64.b64decode(line[2:])
                last = text
                host_set(text)
    now = host_get()
    if now != last:                            # copied on the computer
        last = now
        try:
            s.sendall(b"C " + base64.b64encode(now) + b"\n")
        except OSError:
            break
