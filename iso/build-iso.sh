#!/usr/bin/env bash
# Build the Orionix installer ISO from iso/profile with archiso's mkarchiso.
#
# Usage: ./iso/build-iso.sh
# Output: out/orionix-<date>-x86_64.iso
# Needs: archiso (mkarchiso), ~6 GB free space in out/work
#        in the work directory for the build.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILE="$REPO_DIR/iso/profile"
OUT="${ORIONIX_ISO_OUT:-$REPO_DIR/out}"
WORK="${ORIONIX_ISO_WORK:-$OUT/work}"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
fi

# mkarchiso runs fine as a normal user when user namespaces are available;
# it maps itself to root inside a private namespace. Only fall back to sudo
# when the kernel refuses unprivileged user namespaces.
if (( EUID != 0 )) && ! unshare --map-auto --map-root-user true 2>/dev/null; then
  exec sudo -- "$0" "$@"
fi

if ! command -v mkarchiso >/dev/null 2>&1; then
  echo "mkarchiso not found. Install the archiso package first." >&2
  exit 1
fi

# Re-run as the invoking user's environment for proxy/cache paths.
: "${HOME:=/root}"

echo "==> Staging profile"
rm -rf "$PROFILE/airootfs/opt" "$PROFILE/airootfs/usr/local/lib"
mkdir -p "$PROFILE/airootfs/opt/orionix" "$PROFILE/airootfs/usr/local/lib/orionix"

for item in install.sh bin themes icons logo config branding vendor; do
  cp -a "$REPO_DIR/$item" "$PROFILE/airootfs/opt/orionix/"
done
# Only the wallpapers, fonts and icons are needed from branding.
if [[ -d "$PROFILE/airootfs/opt/orionix/branding" ]]; then
  find "$PROFILE/airootfs/opt/orionix/branding" -mindepth 1 -maxdepth 1 \
    ! -name wallpapers ! -name fonts ! -name icons -exec rm -rf {} +
fi

# Zen Browser: download once into the cache, then ship it in the live image so
# the installer works offline. target-setup.sh moves it to /opt/zen.
ZEN_TARBALL="${ORIONIX_ZEN_TARBALL:-$OUT/cache/zen.tar.xz}"
if [[ ! -f "$ZEN_TARBALL" ]]; then
  echo "==> Downloading Zen Browser"
  mkdir -p "$(dirname "$ZEN_TARBALL")"
  if ! curl -fL --retry 2 -o "$ZEN_TARBALL.part" \
      "https://github.com/zen-browser/desktop/releases/latest/download/zen.linux-x86_64.tar.xz"; then
    rm -f "$ZEN_TARBALL.part"
    echo "Could not download Zen Browser. Set ORIONIX_ZEN_TARBALL to a local zen.linux-x86_64.tar.xz." >&2
    exit 1
  fi
  mv -f "$ZEN_TARBALL.part" "$ZEN_TARBALL"
fi
install -D -m 644 "$ZEN_TARBALL" "$PROFILE/airootfs/opt/orionix/zen.tar.xz"

install -D -m 755 "$REPO_DIR/iso/installer/orionix-install" "$PROFILE/airootfs/usr/local/bin/orionix-install"
install -D -m 755 "$REPO_DIR/iso/installer/orionix-gui-start" "$PROFILE/airootfs/usr/local/bin/orionix-gui-start"
install -D -m 755 "$REPO_DIR/iso/installer/orionix-probe" "$PROFILE/airootfs/usr/local/bin/orionix-probe"
install -D -m 644 "$REPO_DIR/iso/installer/live-hyprland.lua" "$PROFILE/airootfs/root/.config/hypr/hyprland.lua"
install -D -m 755 "$REPO_DIR/iso/installer/target-setup.sh" "$PROFILE/airootfs/usr/local/lib/orionix/target-setup.sh"
install -D -m 644 "$REPO_DIR/iso/packages-target.txt" "$PROFILE/airootfs/usr/local/lib/orionix/packages-target.txt"
# Arch's default mirrorlist ships with every server commented out.
install -D -m 644 "$REPO_DIR/iso/mirrorlist" "$PROFILE/airootfs/etc/pacman.d/mirrorlist"
install -D -m 644 "$REPO_DIR/iso/mirrorlist" "$PROFILE/airootfs/usr/local/lib/orionix/mirrorlist"
# Poppins in the live image for the graphical installer.
install -d "$PROFILE/airootfs/usr/share/fonts/poppins"
cp -f "$REPO_DIR/branding/fonts/"*.ttf "$PROFILE/airootfs/usr/share/fonts/poppins/"

{
  grep -vE '^[[:space:]]*(#|$)' "$REPO_DIR/iso/packages-target.txt"
  grep -vE '^[[:space:]]*(#|$)' "$REPO_DIR/iso/packages-live.txt"
} | awk '!seen[$0]++' > "$PROFILE/packages.x86_64"

cleanup() {
  rm -rf "$PROFILE/airootfs/opt" "$PROFILE/airootfs/usr/local/lib" \
         "$PROFILE/airootfs/usr/local/bin/orionix-install" \
         "$PROFILE/airootfs/usr/local/bin/orionix-gui-start" \
         "$PROFILE/airootfs/usr/local/bin/orionix-probe" \
         "$PROFILE/airootfs/root/.config" "$PROFILE/airootfs/usr/share/fonts/poppins" \
         "$PROFILE/packages.x86_64" "$PROFILE/airootfs/etc/pacman.d/mirrorlist"
}
trap cleanup EXIT

mkdir -p "$OUT" "$(dirname "$WORK")"
# mkarchiso caches build steps in its work directory, so always start clean.
if [[ -e "$WORK" ]]; then
  chmod -R u+rwX "$WORK" 2>/dev/null || true
  rm -rf "$WORK" 2>/dev/null || true
fi
if [[ -e "$WORK" ]]; then
  WORK="$WORK-$(date +%Y%m%d-%H%M%S)"
  echo "==> Old work directory could not be removed; using $WORK"
fi
echo "==> mkarchiso (work: $WORK, out: $OUT)"
# -r: let mkarchiso remove its work directory at the end (also inside its namespace).
mkarchiso -v -r -w "$WORK" -o "$OUT" "$PROFILE"

echo "==> Done"
ls -lh "$OUT"/orionix-*.iso
