# yadwOS PC

yadwOS for real PCs and QEMU: the **JNU 1.0** kernel ([walizka/jnu-bsd](https://github.com/walizka/jnu-bsd),
built from the FreeBSD 15.2 kernel the way Apple's XNU is built from BSD), the FreeBSD base system, X and yadwde,
with the yadwOS look and the yadwOS shell ([walizka/yadwsh](https://github.com/walizka/yadwsh)) on top.

```
yadwOS   yadwde desktop, yadwsh (yadwOS shell + pkg), neofetch with the Y logo, yadwOS boot menu
JNU 1.0  kernel based on FreeBSD 15.2                 (uname: JNU 1.0-RELEASE)
```

| repo | what |
|---|---|
| [jnu](https://github.com/walizka/jnu) | the tiny JNU kernel + yadwOS for ESP32 boards and old PCs, written from scratch |
| [jnu-bsd](https://github.com/walizka/jnu-bsd) | JNU 1.0, the PC kernel (FreeBSD-based) |
| [yadwsh](https://github.com/walizka/yadwsh) | the yadwOS shell as a normal program |
| [yadwos-packages](https://github.com/walizka/yadwos-packages) | yadwOS apps for `pkg install` |
| **yadwos-pc** (this) | the PC system: image, setup script, QEMU launcher, clipboard link |

## Try it in QEMU

Download `yadwos-pc-1.0.img.xz` from the [releases](https://github.com/walizka/yadwos-pc/releases) into this folder, then:

```sh
./run-yadwos.sh
```

Needs QEMU with KVM, OVMF (UEFI firmware, `edk2-ovmf`), and for the shared clipboard a Wayland desktop
(`wl-clipboard`). Your changes are kept in `yadwos-pc.qcow2`.

## Put it on a disk or pendrive (erases it)

```sh
xz -dc yadwos-pc-1.0.img.xz | sudo dd of=/dev/sdX bs=4M conv=fsync status=progress
```

Boots on UEFI and BIOS (Secure Boot off). The first boot grows the system to fill the disk.

## Using it

You land in the yadwOS desktop ([yadw-userland](https://github.com/walizka/yadw-userland)) as `jadwiga`.

- desktop: the dock at the bottom, the **Y** menu top left, **Alt+Space** launcher, **Alt+Enter** terminal,
  **Alt+Tab** switch windows, **Alt+F4** close; drag a window to a screen edge to snap it
- under QEMU the mouse is a USB tablet: it moves in and out of the window freely and the scroll wheel works
- Wi-Fi: Realtek cards (rtw89: RTL8851B, 8852A/B/BT/C, 8922A) work on a real PC
- yadwOS shell: `help`, `neofetch`, `pkg list`, `pkg install cmatrix`; `pkg install firefox` gets FreeBSD packages;
  any other program runs as you'd expect
- copy in st: select with the mouse, **Ctrl+Shift+C** / **Ctrl+Shift+V**; under QEMU it's shared with your computer
- `root` has no password: set one with `su root -c passwd`

Graphics use the plain framebuffer (scfb on UEFI, vesa on BIOS), so no 3D acceleration yet.
Wi-Fi uses FreeBSD's drivers, which cover fewer laptop cards than Linux.

## Files

| path | what |
|---|---|
| `run-yadwos.sh` | runs yadwOS PC in a QEMU window with the shared clipboard |
| `setup/yadwos-setup.sh` | turns FreeBSD 15.2 + the JNU kernel into yadwOS PC (packages, user, autologin, desktop, logo) |
| `clip/yadwos-clipd.c` | clipboard agent inside yadwOS (virtio-serial port `yadwos.clipboard`, uses xclip) |
| `clip/host-clip.py` | the computer's side of the clipboard (wl-copy / wl-paste) |
| `build/` | tools to drive the FreeBSD build VM in QEMU (serial console, SSH, typing) |

## How the image is built

1. FreeBSD 15.2 VM image (`FreeBSD-15.2-RELEASE-amd64-ufs.raw.xz`) in QEMU
2. the JNU kernel: `jnu-bsd/build.sh install`
3. `yadwsh` built from walizka/yadwsh, then `setup/yadwos-setup.sh`
4. copied to a fresh 8 GB GPT disk (BIOS gptboot + EFI loader), without the source tree, logs, or SSH keys

The 1.0 image was made this way by hand, step by step; `yadwos-setup.sh` is those steps as one script.
It was run on the 1.0 image to add the clipboard and shell updates, but a full build from scratch with it
hasn't been tested yet.

## License

The yadwOS parts have no license chosen yet (like walizka/jnu). The system is FreeBSD's, under the BSD license; FreeBSD's copyright
notices stay in place and are printed at boot. FreeBSD is a registered trademark of The FreeBSD Foundation.

## Drivers and firmware

yadwOS PC comes with the drivers and firmware a real PC needs (what linux-firmware is on Linux):
Intel and AMD graphics (drm-kmod with gpu-firmware, Mesa; chosen at each start from the graphics card,
anything else uses the UEFI framebuffer), Wi-Fi for Intel (iwlwifi), Realtek (rtw88, rtw89),
Qualcomm/Atheros (ath10k, ath11k, ath12k) and MediaTek (mt76), Realtek Ethernet, and Bluetooth firmware.

## Login

yadwOS starts with its login screen (yadw-login). Set a password for jadwiga in System Settings >
Users & Login, then turn off "Log in automatically" there.

Under QEMU, `run-yadwos.sh` also gives yadwOS a sound card (Intel HD Audio, through PulseAudio/PipeWire).

## Live USB / SD card and installing

`LIVE=1 setup/yadwos-setup.sh /mnt` makes an image that starts from a USB stick or SD card: yadwOS runs
from it (changes are kept), and the dock has **Install yadwOS** (`yadwos-install`), which erases a disk
of the computer you choose (never the stick it started from), copies yadwOS with your files onto it,
makes it start on UEFI and BIOS, and asks for a password.
