#!/usr/bin/env bash
# Runs inside the new system (arch-chroot) during an Orionix install.
set -euo pipefail

: "${USERNAME:?}" "${USER_PASSWORD:?}" "${HOSTNAME_ARG:?}" "${TZ_ARG:?}"
: "${DISK_ARG:?}" "${IS_UEFI:?}" "${ROOT_UUID:?}"
: "${KEYMAP_ARG:=us}" "${LOCALE_ARG:=en_US.UTF-8}"
: "${XKB_ARG:=$KEYMAP_ARG}"

step() { printf '    %s\n' "$*"; }

# ── Time, language, console ────────────────────────────────────────────────
ln -sf "/usr/share/zoneinfo/$TZ_ARG" /etc/localtime
hwclock --systohc 2>/dev/null || true

sed -i "s/^#\(${LOCALE_ARG} UTF-8\)/\1/" /etc/locale.gen
grep -q "^${LOCALE_ARG} UTF-8" /etc/locale.gen \
  || printf '%s UTF-8\n' "$LOCALE_ARG" >> /etc/locale.gen
locale-gen >/dev/null
printf 'LANG=%s\n' "$LOCALE_ARG" > /etc/locale.conf
printf 'KEYMAP=%s\n' "$KEYMAP_ARG" > /etc/vconsole.conf

# ── Identity ───────────────────────────────────────────────────────────────
printf '%s\n' "$HOSTNAME_ARG" > /etc/hostname
cat > /etc/hosts <<EOF
127.0.0.1 localhost
::1 localhost
127.0.1.1 $HOSTNAME_ARG.localdomain $HOSTNAME_ARG
EOF

cat > /etc/os-release <<'EOF'
NAME="Orionix"
PRETTY_NAME="Orionix"
ID=orionix
ID_LIKE=arch
BUILD_ID=rolling
ANSI_COLOR="0;37"
HOME_URL="https://archlinux.org/"
DOCUMENTATION_URL="https://wiki.archlinux.org/"
SUPPORT_URL="https://archlinux.org/"
BUG_REPORT_URL="https://archlinux.org/"
EOF
cp -f /etc/os-release /etc/orionix-release
printf 'Orionix \\r\n' > /etc/issue

# Arch's default mirrorlist has every server commented out; give the new
# system the Orionix mirrorlist so pacman works after the first boot.
if [[ -f /usr/local/lib/orionix/mirrorlist ]]; then
  install -D -m 644 /usr/local/lib/orionix/mirrorlist /etc/pacman.d/mirrorlist
fi

# ── Accounts ───────────────────────────────────────────────────────────────
passwd -l root >/dev/null
id -u "$USERNAME" >/dev/null 2>&1 || useradd -m -s /bin/bash -G wheel "$USERNAME"
printf '%s:%s\n' "$USERNAME" "$USER_PASSWORD" | chpasswd
install -d -m 755 /etc/sudoers.d
printf '%%wheel ALL=(ALL:ALL) ALL\n' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel

# ── Services ───────────────────────────────────────────────────────────────
systemctl enable NetworkManager >/dev/null 2>&1

# GUI login: auto-login $USERNAME on tty1, Hyprland starts and shows the
# Orionix login screen (hyprlock). No terminal login prompt.
step "Configuring the GUI login"
install -d -m 755 /etc/systemd/system/getty@tty1.service.d
cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf <<EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin $USERNAME --noclear %I \$TERM
EOF

# Keep virtio storage drivers in the initramfs so the install also boots in VMs.
if grep -q '^MODULES=()' /etc/mkinitcpio.conf; then
  sed -i 's/^MODULES=()/MODULES=(virtio_blk virtio_pci virtio_scsi)/' /etc/mkinitcpio.conf
  mkinitcpio -P >/dev/null 2>&1
fi

# ── Orionix desktop for the new user ───────────────────────────────────────
step "Installing the Orionix desktop for $USERNAME"
runuser -u "$USERNAME" -- env HOME="/home/$USERNAME" USER="$USERNAME" \
  xdg-user-dirs-update >/dev/null 2>&1 || true

runuser -u "$USERNAME" -- env HOME="/home/$USERNAME" USER="$USERNAME" \
  PATH="/usr/local/bin:/usr/bin:/bin" \
  bash /opt/orionix/install.sh --skip-packages --theme dark --yes 2>&1 | sed 's/^/    /'

# Keyboard layout chosen in the installer for Hyprland.
if [[ -f "/home/$USERNAME/.config/hypr/hyprland.lua" ]]; then
  sed -i "s/kb_layout = \"[^\"]*\"/kb_layout = \"$XKB_ARG\"/" "/home/$USERNAME/.config/hypr/hyprland.lua"
fi

for f in hypr/hyprland.lua hypr/orionix-colors.lua foot/foot.ini hypr/hyprlock.conf quickshell/orionix-dock/shell.qml quickshell/orionix-keybinds/shell.qml quickshell/bar/shell.qml fastfetch/config.jsonc fastfetch/orionix.txt fastfetch/orionix.svg; do
  [[ -f "/home/$USERNAME/.config/$f" ]] || { printf 'Error: ~/.config/%s was not created\n' "$f" >&2; exit 1; }
done
[[ -x "/home/$USERNAME/.local/bin/orionix-session" ]] || { printf 'Error: orionix-session was not installed\n' >&2; exit 1; }
[[ -x "/home/$USERNAME/.local/bin/orionix-keybinds" ]] || { printf 'Error: orionix-keybinds was not installed\n' >&2; exit 1; }

# ── Poppins font (system-wide) ─────────────────────────────────────────────
if [[ -d /opt/orionix/branding/fonts ]]; then
  step "Installing Poppins"
  mkdir -p /usr/share/fonts/poppins
  cp -f /opt/orionix/branding/fonts/*.ttf /usr/share/fonts/poppins/
  fc-cache -f /usr/share/fonts/poppins >/dev/null 2>&1 || true
fi

# ── Zen Browser (tarball shipped in the ISO; default browser) ──────────────
if [[ -f /opt/orionix/zen.tar.xz ]]; then
  step "Installing Zen Browser"
  rm -rf /opt/zen
  tar -xJf /opt/orionix/zen.tar.xz -C /opt
  install -Dm755 /opt/orionix/config/zen/zen-browser /usr/local/bin/zen-browser
  install -Dm644 /opt/orionix/config/zen/zen.desktop /usr/share/applications/zen.desktop
  install -Dm644 /opt/orionix/branding/icons/zen.png /usr/share/icons/hicolor/128x128/apps/zen.png
  install -Dm644 /opt/orionix/branding/icons/zen.png /usr/share/pixmaps/zen.png
  gtk-update-icon-cache -qtf /usr/share/icons/hicolor >/dev/null 2>&1 || true
  update-desktop-database -q /usr/share/applications >/dev/null 2>&1 || true
  for mime in text/html x-scheme-handler/http x-scheme-handler/https; do
    runuser -u "$USERNAME" -- env HOME="/home/$USERNAME" USER="$USERNAME" \
      xdg-mime default zen.desktop "$mime" >/dev/null 2>&1 || true
  done
  runuser -u "$USERNAME" -- env HOME="/home/$USERNAME" USER="$USERNAME" \
    xdg-settings set default-web-browser zen.desktop >/dev/null 2>&1 || true
  [[ -x /opt/zen/zen ]] || { printf 'Error: Zen Browser did not unpack\n' >&2; exit 1; }
  # Zen exists only now, so pin it (and the terminal) in the dock.
  if [[ -d "/home/$USERNAME/.config/orionix" ]]; then
    printf '{\n  "pinned": ["zen.desktop", "foot.desktop"]\n}\n' \
      > "/home/$USERNAME/.config/orionix/dock.json"
    chown "$USERNAME:$USERNAME" "/home/$USERNAME/.config/orionix/dock.json"
  fi
fi
rm -rf /opt/orionix

# ── Boot loader ────────────────────────────────────────────────────────────
step "Installing the boot loader"
if [[ "$IS_UEFI" == 1 ]]; then
  bootctl --esp-path=/boot install >/dev/null 2>&1
  mkdir -p /boot/loader/entries
  cat > /boot/loader/loader.conf <<'EOF'
timeout 3
default orionix.conf
console-mode max
editor no
EOF
  cat > /boot/loader/entries/orionix.conf <<EOF
title    Orionix
linux    /vmlinuz-linux
initrd   /initramfs-linux.img
options  root=UUID=$ROOT_UUID rw quiet loglevel=3 nowatchdog
EOF
else
  grub-install --target=i386-pc --boot-directory=/boot "$DISK_ARG" >/dev/null
  grub-mkconfig -o /boot/grub/grub.cfg >/dev/null
fi

rm -f /root/orionix-target-setup.sh
step "System configured"
