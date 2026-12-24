#!/usr/bin/env bash
# Orionix installer — turn Arch Linux (or an Arch-based system such as
# Omarchy) into the Orionix desktop: a monochrome Hyprland session with the
# Quickshell Rise bar, the Orionix dock, a light/dark theme switch and
# monochrome icons.
#
# Run as your normal user account, not root.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

DRY_RUN=0
SKIP_PACKAGES=0
THEME="dark"
YES=0
FORCE_STANDALONE=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  --dry-run         Print every action without changing anything.
  --skip-packages   Do not run pacman (assume packages are installed).
  --theme MODE      dark (default), light, or keep (do not switch themes).
  --standalone      Use Orionix's own Hyprland/GTK configs even on Omarchy.
  -y, --yes         Answer yes to prompts.
  -h, --help        Show this help.

What it does:
  * On plain Arch: installs Hyprland, Quickshell, foot, Zen Browser, mpv, vim
    and helpers with pacman, writes Orionix configs, installs Poppins and
    fastfetch, and starts the desktop on login.
  * On Omarchy: keeps Omarchy's Hyprland/shell setup, adds the Orionix themes,
    icons, Rise bar (if not already installed), and the Orionix dock.
  * Installs orionix-theme, orionix-icons, orionix-session into ~/.local/bin.
EOF
}

while (( $# )); do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --skip-packages) SKIP_PACKAGES=1 ;;
    --theme) shift; THEME="${1:-}" ;;
    --theme=*) THEME="${1#*=}" ;;
    --standalone) FORCE_STANDALONE=1 ;;
    -y|--yes) YES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'install.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

case "$THEME" in
  dark|light|keep) ;;
  *) printf 'install.sh: --theme must be dark, light or keep (got: %s)\n' "$THEME" >&2; exit 2 ;;
esac

step() { printf '\n==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }

if (( DRY_RUN == 0 )); then
  if (( EUID == 0 )); then
    printf 'Run install.sh as your normal user, not root.\n' >&2
    exit 1
  fi
else
  note "[dry-run] no files or packages will be changed"
fi

if [[ ! -f /etc/arch-release ]] \
    && ! grep -qiE '^(ID|ID_LIKE)=.*arch' /etc/os-release 2>/dev/null; then
  printf 'Orionix installs on Arch Linux or an Arch-based system.\n' >&2
  exit 1
fi

OMARCHY=0
if (( FORCE_STANDALONE == 0 )) \
    && command -v omarchy-theme-set >/dev/null 2>&1 \
    && [[ -d /usr/share/omarchy ]]; then
  OMARCHY=1
fi

SHARE="$HOME/.local/share/orionix"
BACKUP="$HOME/.config/orionix-backup-$(date +%Y%m%d-%H%M%S)"

PACKAGES=(
  hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk polkit-gnome
  quickshell qt6-declarative qt6-svg qt6-wayland qt6-multimedia qt6-imageformats
  foot nautilus mpv swaybg mako hypridle hyprlock
  networkmanager pipewire pipewire-pulse pipewire-audio wireplumber
  brightnessctl playerctl grim slurp wl-clipboard xdg-utils
  fastfetch jq curl procps-ng util-linux coreutils
  dbus-glib alsa-lib
  ttf-jetbrains-mono-nerd ttf-material-symbols-variable
  gtk3 gtk4 adwaita-icon-theme
)

backup_path() {
  local target="$1" rel
  [[ -e "$target" || -L "$target" ]] || return 0
  rel="${target#"$HOME"/}"
  if (( DRY_RUN )); then
    note "[dry-run] back up ~/$rel -> $BACKUP/"
    return 0
  fi
  mkdir -p "$BACKUP/$(dirname "$rel")"
  cp -a "$target" "$BACKUP/$rel"
  note "backed up ~/$rel"
}

install_packages() {
  step "Packages"
  if (( OMARCHY == 1 )); then
    note "Omarchy detected: using its installed packages"
    for cmd in hyprland quickshell; do
      if ! command -v "$cmd" >/dev/null 2>&1; then
        note "warning: '$cmd' is not installed — install it before login"
      fi
    done
    return 0
  fi
  if (( SKIP_PACKAGES == 1 )); then
    note "package install skipped (--skip-packages)"
    return 0
  fi
  if (( DRY_RUN == 1 )); then
    note "[dry-run] sudo pacman -S --needed --noconfirm ${PACKAGES[*]}"
    return 0
  fi
  if (( YES == 0 )); then
    printf 'Install %d packages with pacman (Hyprland, Quickshell, foot, Nautilus, mpv, vim, fastfetch, fonts)? [Y/n] ' "${#PACKAGES[@]}"
    local answer=""
    read -r answer </dev/tty 2>/dev/null || answer=""
    case "${answer,,}" in
      n|no)
        note "package install skipped"
        return 0
        ;;
    esac
  fi
  sudo pacman -S --needed --noconfirm "${PACKAGES[@]}"
}

# Zen Browser from the official Linux tarball -> /opt/zen, with a launcher,
# desktop entry, icon and default-browser registration.
install_zen() {
  step "Zen Browser"
  if (( OMARCHY == 1 )); then
    note "Omarchy detected: browser left as is"
    return 0
  fi
  if (( SKIP_PACKAGES == 1 )); then
    note "package step skipped (--skip-packages): Zen Browser left as is"
    return 0
  fi
  if (( DRY_RUN == 1 )); then
    note "[dry-run] Zen Browser tarball -> /opt/zen, zen-browser launcher, zen.desktop, default browser"
    return 0
  fi
  if [[ ! -x /opt/zen/zen ]]; then
    local tarball="${ORIONIX_ZEN_TARBALL:-}" tmp=""
    if [[ -z "$tarball" || ! -f "$tarball" ]]; then
      tmp="$(mktemp /tmp/zen.XXXXXX.tar.xz)"
      tarball="$tmp"
      note "downloading Zen Browser..."
      if ! curl -fL --retry 2 -o "$tarball" \
          "https://github.com/zen-browser/desktop/releases/latest/download/zen.linux-x86_64.tar.xz"; then
        note "could not download Zen Browser - skipped"
        rm -f "$tmp"
        return 0
      fi
    fi
    sudo rm -rf /opt/zen
    sudo mkdir -p /opt
    sudo tar -xJf "$tarball" -C /opt
    [[ -n "$tmp" ]] && rm -f "$tmp"
    note "Zen Browser -> /opt/zen"
  else
    note "Zen Browser already present in /opt/zen"
  fi
  if [[ ! -x /opt/zen/zen ]]; then
    note "Zen Browser is missing - skipped"
    return 0
  fi
  sudo install -Dm755 "$REPO_DIR/config/zen/zen-browser" /usr/local/bin/zen-browser
  sudo install -Dm644 "$REPO_DIR/config/zen/zen.desktop" /usr/share/applications/zen.desktop
  sudo install -Dm644 "$REPO_DIR/branding/icons/zen.png" /usr/share/icons/hicolor/128x128/apps/zen.png
  sudo install -Dm644 "$REPO_DIR/branding/icons/zen.png" /usr/share/pixmaps/zen.png
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    sudo gtk-update-icon-cache -qtf /usr/share/icons/hicolor >/dev/null 2>&1 || true
  fi
  if command -v update-desktop-database >/dev/null 2>&1; then
    sudo update-desktop-database -q /usr/share/applications >/dev/null 2>&1 || true
  fi
  command -v xdg-settings >/dev/null 2>&1 && xdg-settings set default-web-browser zen.desktop >/dev/null 2>&1 || true
  if command -v xdg-mime >/dev/null 2>&1; then
    for mime in text/html x-scheme-handler/http x-scheme-handler/https; do
      xdg-mime default zen.desktop "$mime" >/dev/null 2>&1 || true
    done
  fi
  note "zen-browser launcher, zen.desktop, icon and default browser set"
}

# fastfetch with the Orionix logo on every interactive terminal.
install_shell_banner() {
  step "Terminal banner"
  local rc="$HOME/.bashrc"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] fastfetch banner in ~/.bashrc"
    return 0
  fi
  if grep -q 'orionix fastfetch' "$rc" 2>/dev/null; then
    note "fastfetch banner already in ~/.bashrc"
    return 0
  fi
  cat >> "$rc" <<'BANNER'

# orionix fastfetch (interactive shells)
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac
if [[ $- == *i* ]] && command -v fastfetch >/dev/null 2>&1 && [[ -z "${ORIONIX_NO_FASTFETCH:-}" ]]; then
  fastfetch
fi
BANNER
  note "fastfetch banner added to ~/.bashrc"
}

install_payload() {
  step "Installing Orionix files"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] ~/.local/bin/{orionix-theme,orionix-icons,orionix-session,orionix-launcher,orionix-keybinds,orionix-wallpaper}"
    note "[dry-run] ~/.local/share/orionix/{themes,icons,logo,wallpapers}"
    note "[dry-run] ~/.config/quickshell/{orionix-dock,orionix-launcher,orionix-keybinds}"
    note "[dry-run] Poppins -> ~/.local/share/fonts/poppins, fastfetch config -> ~/.config/fastfetch"
    return 0
  fi
  mkdir -p "$HOME/.local/bin" "$SHARE"
  install -m 755 "$REPO_DIR/bin/orionix-theme" "$HOME/.local/bin/orionix-theme"
  install -m 755 "$REPO_DIR/bin/orionix-icons" "$HOME/.local/bin/orionix-icons"
  install -m 755 "$REPO_DIR/bin/orionix-session" "$HOME/.local/bin/orionix-session"
  install -m 755 "$REPO_DIR/bin/orionix-launcher" "$HOME/.local/bin/orionix-launcher"
  install -m 755 "$REPO_DIR/bin/orionix-keybinds" "$HOME/.local/bin/orionix-keybinds"
  install -m 755 "$REPO_DIR/bin/orionix-wallpaper" "$HOME/.local/bin/orionix-wallpaper"

  # Poppins for the terminal and the UI.
  local fonts="$HOME/.local/share/fonts/poppins"
  mkdir -p "$fonts"
  cp -f "$REPO_DIR/branding/fonts/"*.ttf "$fonts/" 2>/dev/null || true
  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$fonts" >/dev/null 2>&1 || true
  fi

  # fastfetch config with the Orionix logo.
  mkdir -p "$HOME/.config/fastfetch"
  install -m 644 "$REPO_DIR/config/fastfetch/config.jsonc" "$HOME/.config/fastfetch/config.jsonc"
  install -m 644 "$REPO_DIR/config/fastfetch/orionix.txt" "$HOME/.config/fastfetch/orionix.txt"
  install -m 644 "$REPO_DIR/config/fastfetch/orionix.svg" "$HOME/.config/fastfetch/orionix.svg"

  rm -rf "$SHARE/themes" "$SHARE/icons" "$SHARE/logo" "$SHARE/wallpapers"
  cp -r "$REPO_DIR/themes" "$SHARE/themes"
  cp -r "$REPO_DIR/icons" "$SHARE/icons"
  cp -r "$REPO_DIR/logo" "$SHARE/logo"
  cp -r "$REPO_DIR/branding/wallpapers" "$SHARE/wallpapers"

  local dock="$HOME/.config/quickshell/orionix-dock"
  if [[ -d "$dock" ]]; then
    rm -rf "$dock"
  fi
  mkdir -p "$(dirname "$dock")"
  cp -r "$REPO_DIR/config/quickshell/orionix-dock" "$dock"
  local launcher="$HOME/.config/quickshell/orionix-launcher"
  if [[ -d "$launcher" ]]; then
    rm -rf "$launcher"
  fi
  cp -r "$REPO_DIR/config/quickshell/orionix-launcher" "$launcher"
  local keybinds="$HOME/.config/quickshell/orionix-keybinds"
  if [[ -d "$keybinds" ]]; then
    rm -rf "$keybinds"
  fi
  cp -r "$REPO_DIR/config/quickshell/orionix-keybinds" "$keybinds"
  note "scripts -> ~/.local/bin, data -> ~/.local/share/orionix"
  note "dock -> ~/.config/quickshell/orionix-dock"
  note "launcher -> ~/.config/quickshell/orionix-launcher"
  note "keybinds -> ~/.config/quickshell/orionix-keybinds"
}

# Print a JSON array body with one browser and one terminal (dock pins).
detect_dock_apps() {
  local id dir out=() group found
  for group in \
    "zen.desktop zen-browser.desktop firefox.desktop google-chrome.desktop brave-browser.desktop" \
    "foot.desktop Alacritty.desktop kitty.desktop org.gnome.Console.desktop"; do
    for id in $group; do
      found=0
      for dir in "$HOME/.local/share/applications" /usr/local/share/applications /usr/share/applications; do
        if [[ -f "$dir/$id" ]]; then
          out+=("\"$id\"")
          found=1
          break
        fi
      done
      (( found )) && break
    done
  done
  local IFS=,
  printf '%s' "${out[*]}"
}

write_dock_config() {
  step "Dock configuration"
  local cfg="$HOME/.config/orionix/dock.json"
  if [[ -f "$cfg" ]]; then
    note "kept existing ~/.config/orionix/dock.json"
    return 0
  fi
  local apps launcher=""
  apps="$(detect_dock_apps)"
  if (( OMARCHY == 1 )); then
    launcher="omarchy-menu"
  fi
  if (( DRY_RUN == 1 )); then
    note "[dry-run] write ~/.config/orionix/dock.json (pinned: [${apps}])"
    return 0
  fi
  mkdir -p "$(dirname "$cfg")"
  if [[ -n "$launcher" ]]; then
    printf '{\n  "pinned": [%s],\n  "launcher": "%s"\n}\n' "$apps" "$launcher" > "$cfg"
  else
    printf '{\n  "pinned": [%s]\n}\n' "$apps" > "$cfg"
  fi
  note "wrote ~/.config/orionix/dock.json"
}

install_icon_themes() {
  step "Monochrome icon themes"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] build Orionix-Mono-Dark and Orionix-Mono-Light in ~/.local/share/icons"
    return 0
  fi
  ORIONIX_DATA_DIR="$SHARE" "$HOME/.local/bin/orionix-icons" >/dev/null
  note "~/.local/share/icons/Orionix-Mono-Dark"
  note "~/.local/share/icons/Orionix-Mono-Light"
}

install_rise() {
  step "Quickshell Rise bar"
  local bar="$HOME/.config/quickshell/bar"
  local vendor="$REPO_DIR/vendor/quickshell-dots"
  if [[ -f "$bar/shell.qml" ]]; then
    note "existing bar at ~/.config/quickshell/bar kept as is"
  elif [[ ! -f "$vendor/versions/V1/shell.qml" ]]; then
    note "vendored Quickshell Rise payload missing — skipped"
  elif (( DRY_RUN == 1 )); then
    note "[dry-run] install vendored Quickshell Rise V1/V2 payload -> ~/.config/quickshell/bar"
  else
    mkdir -p "$bar"
    cp -r "$vendor/versions/V1/." "$bar/"
    printf 'V1\n' > "$bar/.qsrise"
    install -Dm755 "$vendor/scripts/qs-barctl" "$HOME/.config/quickshell/bin/qs-barctl"
    # The bar's launcher wordmark is a tinted image; use the Orionix wordmark.
    if [[ -f "$REPO_DIR/config/quickshell/bar-wordmark.png" ]]; then
      find "$bar" -path '*/assets/bob2.png' -exec cp -f "$REPO_DIR/config/quickshell/bar-wordmark.png" {} \;
    fi
    note "installed Quickshell Rise -> ~/.config/quickshell/bar"
  fi

  if (( OMARCHY == 1 )); then
    local theme_hook="$HOME/.config/omarchy/hooks/theme-set.d/50-quickshell-bar.sh"
    local boot_hook="$HOME/.config/omarchy/hooks/post-boot.d/quickshell-rise"
    if [[ ! -f "$theme_hook" ]]; then
      if (( DRY_RUN == 1 )); then
        note "[dry-run] install theme hook $theme_hook"
      else
        install -Dm755 "$vendor/hooks/50-quickshell-bar.sh" "$theme_hook"
        note "theme hook -> ~/.config/omarchy/hooks/theme-set.d/50-quickshell-bar.sh"
      fi
    fi
    if [[ ! -f "$boot_hook" ]]; then
      if (( DRY_RUN == 1 )); then
        note "[dry-run] install post-boot hook $boot_hook"
      else
        install -Dm755 "$vendor/contrib/post-boot.d/quickshell-rise" "$boot_hook"
        note "post-boot hook -> ~/.config/omarchy/hooks/post-boot.d/quickshell-rise"
      fi
    fi
  fi
}

install_omarchy_themes() {
  step "Orionix themes for Omarchy"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] ~/.config/omarchy/themes/orionix-{dark,light}"
    note "[dry-run] post-boot hook ~/.config/omarchy/hooks/post-boot.d/zz-orionix"
    return 0
  fi
  local dest="$HOME/.config/omarchy/themes" mode
  mkdir -p "$dest"
  for mode in dark light; do
    rm -rf "$dest/orionix-$mode"
    cp -r "$REPO_DIR/themes/omarchy/orionix-$mode" "$dest/orionix-$mode"
  done
  note "themes -> ~/.config/omarchy/themes/orionix-dark, orionix-light"

  local hook="$HOME/.config/omarchy/hooks/post-boot.d/zz-orionix"
  mkdir -p "$(dirname "$hook")"
  cat > "$hook" <<'HOOK'
#!/usr/bin/env bash
# Orionix: start the dock (and any missing Orionix session pieces) after login.
"$HOME/.local/bin/orionix-session" >/dev/null 2>&1 || true
HOOK
  chmod 755 "$hook"
  note "post-boot hook -> ~/.config/omarchy/hooks/post-boot.d/zz-orionix"
}

install_standalone_configs() {
  step "Orionix configs for plain Arch"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] ~/.config/hypr/{hyprland.lua,hypridle.conf}"
    note "[dry-run] ~/.config/foot/foot.ini"
    note "[dry-run] /usr/share/wayland-sessions/orionix.desktop"
    return 0
  fi
  local rel target src
  for rel in hypr/hyprland.lua hypr/hypridle.conf foot/foot.ini; do
    target="$HOME/.config/$rel"
    if [[ -f "$target" ]]; then
      backup_path "$target"
    fi
    install -Dm644 "$REPO_DIR/config/$rel" "$target"
  done
  note "configs -> ~/.config/hypr, ~/.config/foot"

  # Wallpaper picker hook: the Rise picker calls omarchy-theme-bg-set; on
  # standalone Arch Orionix supplies it, and it never changes the palette.
  local bgset="$HOME/.local/bin/omarchy-theme-bg-set"
  if [[ -f /usr/bin/omarchy-theme-bg-set || -L "$bgset" || -f "$bgset" ]]; then
    note "wallpaper hook already present"
  else
    cat > "$bgset" <<'BGEOF'
#!/usr/bin/env bash
# Orionix: wallpaper picker hook for the Quickshell Rise picker.
exec "$HOME/.local/bin/orionix-wallpaper" "$@"
BGEOF
    chmod 755 "$bgset"
    note "wallpaper hook -> ~/.local/bin/omarchy-theme-bg-set"
  fi

  src="$REPO_DIR/config/wayland-sessions/orionix.desktop"
  local session_entry="/usr/share/wayland-sessions/orionix.desktop"
  if [[ -f "$session_entry" ]]; then
    if grep -q '^Exec=Hyprland$' "$session_entry" 2>/dev/null; then
      # Older installs started the Hyprland binary directly; use the wrapper.
      if [[ -w "$session_entry" ]]; then
        sed -i 's/^Exec=Hyprland$/Exec=start-hyprland/' "$session_entry"
        note "session entry updated to start-hyprland"
      elif sudo -n true 2>/dev/null || sudo -v 2>/dev/null; then
        if sudo sed -i 's/^Exec=Hyprland$/Exec=start-hyprland/' "$session_entry" 2>/dev/null; then
          note "session entry updated to start-hyprland"
        else
          note "could not update $session_entry (optional)"
        fi
      else
        note "session entry still starts Hyprland directly; run: sudo sed -i 's/^Exec=Hyprland\$/Exec=start-hyprland/' $session_entry"
      fi
    else
      note "session entry already installed"
    fi
  elif [[ -d /usr/share/wayland-sessions ]]; then
    if [[ -w /usr/share/wayland-sessions ]]; then
      install -m 644 "$src" "$session_entry"
      note "session entry -> $session_entry"
    elif sudo -n true 2>/dev/null || sudo -v 2>/dev/null; then
      if sudo install -m 644 "$src" "$session_entry" 2>/dev/null; then
        note "session entry -> $session_entry"
      else
        note "could not write $session_entry (optional)"
      fi
    fi
  fi

  # Start Orionix on the first console after login.
  local profile="$HOME/.bash_profile"
  touch "$profile"
  if grep -q 'orionix session auto-start' "$profile"; then
    if grep -q '^[[:space:]]*exec Hyprland$' "$profile"; then
      # Older installs started the Hyprland binary directly; use the wrapper.
      sed -i 's/^\([[:space:]]*\)exec Hyprland$/\1exec start-hyprland/' "$profile"
      note "login auto-start updated to start-hyprland in ~/.bash_profile"
    else
      note "login auto-start already in ~/.bash_profile"
    fi
  else
    cat >> "$profile" <<'PROFILE'

# orionix session auto-start (tty1)
export PATH="$HOME/.local/bin:$PATH"
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -z "${DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
  exec start-hyprland
fi
PROFILE
    note "login auto-start added to ~/.bash_profile"
  fi

  # GUI login: boot to Hyprland and show the Orionix login screen (hyprlock)
  # instead of a terminal login prompt.
  local dropin_dir="/etc/systemd/system/getty@tty1.service.d"
  local login_user="${USER:-$(id -un)}"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] tty1 autologin for $login_user, then Orionix login screen (hyprlock)"
  elif [[ -n "${ORIONIX_NO_AUTOLOGIN:-}" ]]; then
    note "tty1 autologin skipped (ORIONIX_NO_AUTOLOGIN)"
  elif [[ -f "$dropin_dir/autologin.conf" ]] && grep -q -- "--autologin $login_user" "$dropin_dir/autologin.conf" 2>/dev/null; then
    note "GUI login already configured"
  elif [[ -t 0 ]] && (sudo -n true 2>/dev/null || sudo -v 2>/dev/null); then
    if sudo install -d -m 755 "$dropin_dir" 2>/dev/null \
        && printf '[Service]\nExecStart=\nExecStart=-/usr/bin/agetty --autologin %s --noclear %%I $TERM\n' "$login_user" \
           | sudo tee "$dropin_dir/autologin.conf" >/dev/null; then
      note "GUI login: tty1 auto-login -> Orionix login screen"
    else
      note "could not set tty1 auto-login; log in on tty1 to start the desktop"
    fi
  else
    note "tty1 auto-login not set (needs root); log in on tty1 to start the desktop"
  fi
}

apply_theme() {
  step "Theme"
  if [[ "$THEME" == keep ]]; then
    note "theme left unchanged (--theme keep)"
    return 0
  fi
  local reload=()
  (( OMARCHY == 0 )) && reload+=(--standalone)
  if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    reload+=(--no-reload)
  fi
  if (( DRY_RUN == 1 )); then
    note "[dry-run] orionix-theme ${reload[*]} $THEME"
    return 0
  fi
  ORIONIX_DATA_DIR="$SHARE" "$HOME/.local/bin/orionix-theme" "${reload[@]}" "$THEME"
}

start_now() {
  step "Session"
  if (( DRY_RUN == 1 )); then
    note "[dry-run] ~/.local/bin/orionix-session"
    return 0
  fi
  if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    ORIONIX_DATA_DIR="$SHARE" "$HOME/.local/bin/orionix-session" || true
    note "desktop pieces started (log: ~/.local/state/orionix/session.log)"
  else
    note "not inside a Hyprland session; Orionix starts at next login"
  fi
}

install_packages
install_zen
install_payload
write_dock_config
install_icon_themes
install_rise
if (( OMARCHY == 1 )); then
  install_omarchy_themes
else
  install_standalone_configs
  install_shell_banner
fi
apply_theme
start_now

step "Done"
if (( OMARCHY == 1 )); then
  note "Base: Omarchy (Arch) — Orionix themes, icons, bar and dock installed."
else
  note "Base: Arch Linux — Hyprland + Quickshell Rise bar + Orionix dock + Zen Browser installed."
    note "Login through the 'Orionix' session (Hyprland) or run: start-hyprland"
fi
note "Switch modes any time: orionix-theme light | dark | toggle"
note "Remove Orionix: ./uninstall.sh"
