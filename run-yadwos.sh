#!/bin/sh
# Run yadwOS PC in a QEMU window (Linux host with Wayland for the shared clipboard).
# First run: unpacks yadwos-pc-1.0.img.xz (from the GitHub release) and makes yadwos-pc.qcow2,
# which keeps your changes. The clipboard is shared with this computer.
set -e
cd "$(dirname "$0")"
OVMF=${OVMF:-/usr/share/edk2/x64}
if [ ! -f yadwos-pc.qcow2 ]; then
    if [ ! -f yadwos-pc.img ]; then
        echo "Unpacking yadwos-pc-1.0.img.xz (8 GB)..."
        xz -dc yadwos-pc-1.0.img.xz > yadwos-pc.img
    fi
    qemu-img create -q -f qcow2 -b yadwos-pc.img -F raw yadwos-pc.qcow2 20G
fi
[ -f yadwos-vars.fd ] || cp "$OVMF/OVMF_VARS.4m.fd" yadwos-vars.fd

CLIP="$PWD/clip.sock"
python3 clip/host-clip.py "$CLIP" &
CLIP_PID=$!
qemu-system-x86_64 -name yadwOS -enable-kvm -cpu host -smp 4 -m 4G \
  -drive if=pflash,format=raw,readonly=on,file="$OVMF/OVMF_CODE.4m.fd" \
  -drive if=pflash,format=raw,file=yadwos-vars.fd \
  -drive file=yadwos-pc.qcow2,format=qcow2,if=virtio \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0,romfile= -vga std -display gtk,zoom-to-fit=on \
  -device piix3-usb-uhci,id=uhci,bus=pci.0,addr=0x1d -device usb-tablet,bus=uhci.0 \
  -audiodev pa,id=snd0 -device ich9-intel-hda,bus=pci.0,addr=0x1b -device hda-duplex,audiodev=snd0 \
  -device virtio-serial-pci \
  -chardev socket,id=clip,path="$CLIP",server=on,wait=off \
  -device virtserialport,chardev=clip,name=yadwos.clipboard \
  -monitor unix:"$PWD/monitor.sock",server=on,wait=off || true
kill $CLIP_PID 2>/dev/null || true
