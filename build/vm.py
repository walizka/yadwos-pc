#!/usr/bin/env python3
"""Drive the FreeBSD build VM over its serial console.
usage: vm.py start            boot the VM in the background (serial on vm.sock, ssh on port 2222)
       vm.py send 'text'      type a line on the console and print what comes back
       vm.py stop             power off"""
import os, socket, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
SOCK = os.path.join(HERE, "vm.sock")
LOG = os.path.join(HERE, "vm.log")

def start():
    if os.path.exists(SOCK): os.remove(SOCK)
    args = ["qemu-system-x86_64", "-name", "jnu-build", "-enable-kvm", "-cpu", "host", "-smp", "8", "-m", "8G",
            "-drive", f"file={HERE}/build-vm.raw,format=raw,if=virtio",
            *(["-drive", f"file={HERE}/out.raw,format=raw,if=virtio"] if os.path.exists(f"{HERE}/out.raw") and not os.environ.get("NO_OUT") else []),
            *(["-drive", f"file={os.environ['EXTRA']},if=virtio"] if os.environ.get("EXTRA") else []),
            "-netdev", "user,id=n,hostfwd=tcp:127.0.0.1:2222-:22", "-device", "virtio-net,netdev=n",
            "-display", "none", "-serial", f"unix:{SOCK},server,nowait",
            "-monitor", f"unix:{SOCK}.mon,server,nowait", "-daemonize", "-pidfile", f"{HERE}/vm.pid"]
    subprocess.run(args, check=True)
    print("started")

def conn():
    s = socket.socket(socket.AF_UNIX); s.connect(SOCK); s.settimeout(0.3); return s

def drain(s, wait):
    out, end = b"", time.time() + wait
    while time.time() < end:
        try:
            d = s.recv(65536)
            if d: out += d; end = max(end, time.time() + 1.0)
        except socket.timeout: pass
    return out

def send(text, wait=3.0):
    s = conn()
    drain(s, 0.3)
    s.send(text.encode() + b"\r")
    sys.stdout.write(drain(s, wait).decode(errors="replace"))

if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "start": start()
    elif cmd == "send": send(sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 3.0)
    elif cmd == "read": s = conn(); sys.stdout.write(drain(s, float(sys.argv[2])).decode(errors="replace"))
    elif cmd == "stop":
        s = socket.socket(socket.AF_UNIX); s.connect(SOCK + ".mon"); s.send(b"system_powerdown\n")
