#!/bin/sh
# Turn a FreeBSD 15.2 system with the JNU kernel (see walizka/jnu-bsd) into yadwOS PC:
# X + the yadwOS desktop (walizka/yadw-userland), user jadwiga with autologin into it, the yadwOS shell (yadwsh),
# neofetch with the yadwOS logo, and the QEMU clipboard link.
#
# usage (as root):  yadwos-setup.sh [ROOT]
#   ROOT: where the system is mounted (default /). Needs ./yadwsh next to it (built from walizka/yadwsh)
#   and a checkout of walizka/yadw-userland, or set YADWSH= / USERLAND= to their paths.
set -e
R=${1:-/}
HERE=$(dirname "$(realpath "$0")")
YADWSH=${YADWSH:-$HERE/yadwsh}
USERLAND=${USERLAND:-$HERE/yadw-userland}

# ---- packages ----
env ASSUME_ALWAYS_YES=yes pkg -r "$R" install -q xorg-minimal xf86-video-scfb xf86-video-vesa xf86-input-libinput \
    st xclip fastfetch noto-basic dejavu xauth xinit firefox \
    wifi-firmware-rtw89-kmod     # Realtek Wi-Fi 6/7 (RTL8851B, 8852A/B/BT/C, 8922A)

# ---- drivers and firmware for real PCs (what linux-firmware is on Linux) ----
#   graphics: drm-kmod (Intel i915, AMD amdgpu/radeon) with gpu-firmware-kmod, Mesa, the X drivers
#   Wi-Fi: Intel (iwlwifi), Realtek (rtw88, rtw89), Qualcomm/Atheros (ath10k, ath11k, ath12k), MediaTek (mt76)
#   Ethernet: Realtek re; Bluetooth: Intel and Broadcom firmware
env ASSUME_ALWAYS_YES=yes pkg -r "$R" install -q drm-kmod gpu-firmware-kmod mesa-dri mesa-libs \
    xf86-video-amdgpu xf86-video-ati xf86-video-intel \
    wifi-firmware-iwlwifi-kmod wifi-firmware-rtw88-kmod wifi-firmware-ath10k-kmod wifi-firmware-ath11k-kmod \
    wifi-firmware-ath12k-kmod wifi-firmware-mt76-kmod realtek-re-kmod iwmbt-firmware bluez-firmware

# ---- programs: yadwsh and the clipboard agent ----
install -m 755 "$YADWSH" "$R/usr/local/bin/yadwsh"
cc -O2 -o "$R/usr/local/bin/yadwos-clipd" "$HERE/../clip/yadwos-clipd.c"
grep -q yadwsh "$R/etc/shells" || echo /usr/local/bin/yadwsh >> "$R/etc/shells"

# ---- boot menu, host name, drivers ----
touch "$R/boot/loader.conf"
sysrc -R "$R" -f /boot/loader.conf loader_brand=yadwos loader_logo=yadwos loader_menu_title=yadwOS \
    autoboot_delay=3 virtio_console_load=YES >/dev/null
sysrc -R "$R" hostname=yadwos dbus_enable=YES growfs_enable=YES >/dev/null
sysrc -R "$R" kld_list+=if_rtw89 >/dev/null      # rtw89: Realtek Wi-Fi driver, loaded at boot
grep -q yadwos.clipboard "$R/etc/devfs.conf" || echo "perm vtcon/yadwos.clipboard 0666" >> "$R/etc/devfs.conf"
echo "Welcome to yadwOS (JNU kernel, based on FreeBSD)." > "$R/etc/motd.template"

# graphics driver, decided at each boot from the graphics card: Intel and AMD get their real driver
# (drm-kmod + modesetting: full speed, every resolution), anything else the UEFI framebuffer or BIOS VESA
cat > "$R/etc/rc.local" <<'RC'
#!/bin/sh
# yadwOS: pick the graphics driver for this PC
if [ "$(sysctl -n machdep.bootmethod)" = UEFI ]; then drv=scfb; else drv=vesa; fi
gpu=$(pciconf -l | awk '/class=0x03/ { for (i = 1; i <= NF; i++) if ($i ~ /^vendor=/) { print $i; exit } }')
case $gpu in
vendor=0x8086) kldload -n i915kms 2>/dev/null && drv=modesetting ;;
vendor=0x1002) kldload -n amdgpu 2>/dev/null && drv=modesetting || { kldload -n radeonkms 2>/dev/null && drv=modesetting; } ;;
esac
mkdir -p /usr/local/etc/X11/xorg.conf.d
printf 'Section "Device"\n\tIdentifier "Card0"\n\tDriver "%s"\nEndSection\n' "$drv" \
    > /usr/local/etc/X11/xorg.conf.d/20-yadwos-video.conf
RC
chmod 755 "$R/etc/rc.local"

# ---- user jadwiga, logged in automatically by the login screen until she sets a password ----
pw -R "$R" usershow jadwiga >/dev/null 2>&1 || pw -R "$R" useradd jadwiga -m -G wheel,video -s /bin/sh -c Jadwiga
pw -R "$R" groupmod operator -m jadwiga          # Restart / Shut Down from the Y menu

# the desktop: yadwde, its apps, icons, the session (~/.xinitrc) and the login screen (yadw-login)
sh "$USERLAND/install.sh" jadwiga "$R"
H="$R/home/jadwiga"

# the installer: copies a running yadwOS (live USB / SD card) to a disk of the computer
install -m 755 "$HERE/yadwos-install" "$R/usr/local/sbin/yadwos-install"
grep -q yadwos-install "$R/usr/local/etc/doas.conf" 2>/dev/null ||
    echo "permit nopass :wheel as root cmd /usr/local/sbin/yadwos-install" >> "$R/usr/local/etc/doas.conf"
if [ -n "${LIVE:-}" ]; then          # LIVE=1: an image to start from a USB stick or SD card
    mkdir -p "$R/usr/local/share/applications"
    cat > "$R/usr/local/share/applications/yadwos-install.desktop" <<'DT'
[Desktop Entry]
Type=Application
Name=Install yadwOS
Comment=Put yadwOS on this computer's disk
Exec=yadw-term -t "Install yadwOS" -e doas /usr/local/sbin/yadwos-install
Icon=system-software-install
DT
    { grep -v '^#' "$R/usr/local/share/yadwde/dock.example"
      echo 'Install yadwOS | yadw-term -c YadwosInstall -t "Install yadwOS" -e doas /usr/local/sbin/yadwos-install | YadwosInstall | system-software-install'
    } > "$H/.config/yadwde/dock"
    chown 1001:1001 "$H/.config/yadwde/dock"
fi

# neofetch = fastfetch with the yadwOS logo
mkdir -p "$R/usr/local/share/yadwos" "$H/.config/fastfetch"
cat > "$R/usr/local/share/yadwos/logo.txt" <<'L'
$1 \\        //
$1  \\      //
$1   \\    //
$1    \\  //
$1     \\//
$1      ||
$1      ||
$1      ||
L
cat > "$H/.config/fastfetch/config.jsonc" <<'J'
{
  "logo": { "source": "/usr/local/share/yadwos/logo.txt", "color": { "1": "cyan" } },
  "display": { "color": { "keys": "cyan" } },
  "modules": [
    "title", "separator",
    { "type": "custom", "key": "OS", "format": "yadwOS 1.0 (amd64)" },
    "kernel", "uptime", "packages", "shell", "wm", "terminal", "cpu", "gpu", "memory", "disk", "colors"
  ]
}
J
ln -sf fastfetch "$R/usr/local/bin/neofetch"
U=$(pw -R "$R" usershow jadwiga | cut -d: -f3)
chown -R "$U:$U" "$H"
echo "yadwOS PC set up in $R"
