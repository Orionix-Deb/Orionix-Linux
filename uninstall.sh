#!/usr/bin/env bash
# Orionix uninstaller — removes the files install.sh added.
# It does not touch Quickshell Rise itself, Omarchy's configs, or your files.
set -euo pipefail

DRY_RUN=0
while (( $# )); do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      echo "Usage: ./uninstall.sh [--dry-run]"
      exit 0
      ;;
    *) echo "uninstall.sh: unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

remove() {
  local target="$1"
  [[ -e "$target" || -L "$target" ]] || return 0
  if (( DRY_RUN == 1 )); then
    printf '    [dry-run] remove %s\n' "$target"
  else
    rm -rf "$target"
    printf '    removed %s\n' "$target"
  fi
}

DOCK="$HOME/.config/quickshell/orionix-dock/shell.qml"
if (( DRY_RUN == 0 )) && pgrep -f "[q]uickshell .*-p $DOCK" >/dev/null 2>&1; then
  pkill -f "[q]uickshell .*-p $DOCK" 2>/dev/null || true
  printf '    stopped the Orionix dock\n'
fi

remove "$HOME/.local/bin/orionix-theme"
remove "$HOME/.local/bin/orionix-icons"
remove "$HOME/.local/bin/orionix-session"
remove "$HOME/.local/bin/orionix-launcher"
remove "$HOME/.local/bin/orionix-keybinds"
remove "$HOME/.local/bin/orionix-wallpaper"
if [[ -f "$HOME/.local/bin/omarchy-theme-bg-set" ]] \
    && grep -q 'orionix-wallpaper' "$HOME/.local/bin/omarchy-theme-bg-set" 2>/dev/null; then
  remove "$HOME/.local/bin/omarchy-theme-bg-set"
fi
remove "$HOME/.local/share/orionix"
remove "$HOME/.local/share/fonts/poppins"
remove "$HOME/.config/fastfetch/config.jsonc"
remove "$HOME/.config/fastfetch/orionix.txt"
remove "$HOME/.config/fastfetch/orionix.svg"
remove "$HOME/.config/quickshell/orionix-dock"
remove "$HOME/.config/quickshell/orionix-launcher"
remove "$HOME/.config/quickshell/orionix-keybinds"
remove "$HOME/.local/share/icons/Orionix-Mono-Dark"
remove "$HOME/.local/share/icons/Orionix-Mono-Light"
remove "$HOME/.config/omarchy/themes/orionix-dark"
remove "$HOME/.config/omarchy/themes/orionix-light"
remove "$HOME/.config/omarchy/hooks/post-boot.d/zz-orionix"
remove "$HOME/.config/orionix"
remove "$HOME/.local/state/orionix"

printf '\nOrionix files removed.\n'
printf 'Kept: Quickshell Rise (~/.config/quickshell/bar), your Hyprland/Omarchy configs, and backups.\n'
if command -v omarchy-theme-current >/dev/null 2>&1; then
  current="$(omarchy-theme-current 2>/dev/null || true)"
  case "$current" in
    *Orionix*)
      printf 'Current Omarchy theme is still Orionix. Switch back with: omarchy-theme-set vantablack\n'
      ;;
  esac
fi
