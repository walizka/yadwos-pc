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

# X driver: UEFI framebuffer or BIOS VESA, decided at each boot
cat > "$R/etc/rc.local" <<'RC'
#!/bin/sh
# yadwOS: pick the X graphics driver for how the PC booted (UEFI framebuffer or BIOS VESA)
if [ "$(sysctl -n machdep.bootmethod)" = UEFI ]; then drv=scfb; else drv=vesa; fi
mkdir -p /usr/local/etc/X11/xorg.conf.d
printf 'Section "Device"\n\tIdentifier "Card0"\n\tDriver "%s"\nEndSection\n' "$drv" \
    > /usr/local/etc/X11/xorg.conf.d/20-yadwos-video.conf
RC
chmod 755 "$R/etc/rc.local"

# ---- user jadwiga, logged in automatically on the first console ----
pw -R "$R" usershow jadwiga >/dev/null 2>&1 || pw -R "$R" useradd jadwiga -m -G wheel,video -s /bin/sh -c Jadwiga
pw -R "$R" groupmod operator -m jadwiga          # Restart / Shut Down from the Y menu
grep -q '^yadwos.Pc' "$R/etc/gettytab" || printf '\nyadwos.Pc:\\\n\t:al=jadwiga:tc=Pc:\n' >> "$R/etc/gettytab"
sed -i '' 's|^ttyv0.*|ttyv0\t"/usr/libexec/getty yadwos.Pc"\t\txterm\tonifexists secure|' "$R/etc/ttys"

# the desktop: yadwde, its apps, icons and the session (~/.xinitrc)
sh "$USERLAND/install.sh" jadwiga "$R"
H="$R/home/jadwiga"
grep -q startx "$H/.profile" 2>/dev/null || cat >> "$H/.profile" <<'P'
# start the desktop on the first console
[ "$(tty)" = /dev/ttyv0 ] && [ -z "$DISPLAY" ] && exec startx
P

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
