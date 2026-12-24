#!/usr/bin/env bash
# Run Orionix in QEMU.
#
# First run: boots the installer ISO against a new virtual disk.
# Install Orionix in the VM, reboot, and the VM starts Orionix from disk.
# Later runs boot the installed system directly.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VM_DIR="${ORIONIX_VM_DIR:-$REPO_DIR/vm}"
OUT_DIR="${ORIONIX_ISO_OUT:-$REPO_DIR/out}"

ISO=""
DISK="${ORIONIX_VM_DISK:-$VM_DIR/orionix.qcow2}"
DISK_SIZE_GB=24
RAM=4096
CPUS=4
DISPLAY_MODE="gtk"
GL="auto"
MONITOR_SOCKET=""
DO_INSTALL=0
AUTO=0

usage() {
  cat <<'EOF'
Usage: vm/run-vm.sh [options]

Options:
  --install          Erase the VM disk and boot the installer ISO.
  --iso FILE         Installer ISO to use (default: newest out/orionix-*.iso).
  --disk FILE        Virtual disk file (default: vm/orionix.qcow2).
  --size GB          Size of a new virtual disk (default: 24).
  --ram MB           Memory in MB (default: 4096).
  --cpus N           CPU cores (default: 4).
  --display MODE     gtk (default), sdl, vnc or none.
  --gl on|off        Use virgl GPU acceleration (default: auto).
  --monitor SOCK     Add a QEMU monitor on this unix socket.
  --auto             Unattended install: no window, log to vm/install.log.
  -h, --help         Show this help.

The VM uses UEFI (OVMF), KVM when available, and user-mode networking.
EOF
}

while (( $# )); do
  case "$1" in
    --install) DO_INSTALL=1 ;;
    --iso) shift; ISO="${1:-}" ;;
    --disk) shift; DISK="${1:-}" ;;
    --size) shift; DISK_SIZE_GB="${1:-24}" ;;
    --ram) shift; RAM="${1:-4096}" ;;
    --cpus) shift; CPUS="${1:-4}" ;;
    --display) shift; DISPLAY_MODE="${1:-gtk}" ;;
    --gl) shift; GL="${1:-auto}" ;;
    --monitor) shift; MONITOR_SOCKET="${1:-}" ;;
    --auto) AUTO=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'run-vm.sh: unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

for cmd in qemu-system-x86_64 qemu-img; do
  command -v "$cmd" >/dev/null 2>&1 || { printf 'Missing %s. Install qemu-full.\n' "$cmd" >&2; exit 1; }
done

OVMF_CODE=""
OVMF_VARS_TEMPLATE=""
for dir in /usr/share/edk2/x64 /usr/share/edk2-ovmf/x64 /usr/share/OVMF; do
  if [[ -f "$dir/OVMF_CODE.4m.fd" && -f "$dir/OVMF_VARS.4m.fd" ]]; then
    OVMF_CODE="$dir/OVMF_CODE.4m.fd"; OVMF_VARS_TEMPLATE="$dir/OVMF_VARS.4m.fd"; break
  elif [[ -f "$dir/OVMF_CODE.fd" && -f "$dir/OVMF_VARS.fd" ]]; then
    OVMF_CODE="$dir/OVMF_CODE.fd"; OVMF_VARS_TEMPLATE="$dir/OVMF_VARS.fd"; break
  fi
done
if [[ -z "$OVMF_CODE" ]]; then
  printf 'OVMF firmware not found. Install edk2-ovmf.\n' >&2
  exit 1
fi

mkdir -p "$VM_DIR"

find_iso() {
  local f
  f="$(ls -t "$OUT_DIR"/orionix-*.iso 2>/dev/null | head -1 || true)"
  if [[ -z "$f" ]]; then
    printf 'No ISO found in %s. Build it first: ./iso/build-iso.sh\n' "$OUT_DIR" >&2
    exit 1
  fi
  printf '%s\n' "$f"
}

iso_uuid() {
  local iso="$1" val=""
  val="$(bsdtar -xOf "$iso" loader/entries/01-archiso-linux.conf 2>/dev/null | grep -o 'archisosearchuuid=[^ ]*' | head -1 | cut -d= -f2 || true)"
  [[ -n "$val" ]] || val="$(bsdtar -xOf "$iso" boot/grub/grub.cfg 2>/dev/null | grep -o 'archisosearchuuid=[^ "]*' | head -1 | cut -d= -f2 || true)"
  printf '%s\n' "$val"
}

disk_installed() {
  [[ -f "$DISK" ]] || return 1
  if command -v python3 >/dev/null 2>&1; then
    [[ "$(python3 "$REPO_DIR/vm/qcow2-probe.py" "$DISK" 2>/dev/null || true)" == "orionix" ]]
  else
    [[ -f "$VM_DIR/.installed" ]]
  fi
}

QEMU=(qemu-system-x86_64
  -machine q35
  -m "$RAM"
  -smp "$CPUS"
  -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
  -drive "if=pflash,format=raw,file=$VM_DIR/OVMF_VARS.fd"
  -nic user,model=virtio-net-pci
  -audiodev none,id=noaudio
)

if [[ -w /dev/kvm ]]; then
  QEMU+=(-accel kvm -cpu host)
else
  QEMU+=(-accel tcg -cpu max)
fi

# ── Unattended install ─────────────────────────────────────────────────────
if (( AUTO )); then
  ISO="${ISO:-$(find_iso)}"
  [[ -f "$ISO" ]] || { printf 'ISO not found: %s\n' "$ISO" >&2; exit 1; }
  bootdir="$VM_DIR/.boot"
  mkdir -p "$bootdir"
  bsdtar -xf "$ISO" -C "$bootdir" arch/boot/x86_64/vmlinuz-linux arch/boot/x86_64/initramfs-linux.img 2>/dev/null || {
    printf 'Could not extract kernel and initramfs from %s\n' "$ISO" >&2; exit 1; }
  uuid="$(iso_uuid "$ISO")"
  rm -f "$DISK" "$VM_DIR/.installed"
  qemu-img create -f qcow2 "$DISK" "${DISK_SIZE_GB}G" >/dev/null
  cp -f "$OVMF_VARS_TEMPLATE" "$VM_DIR/OVMF_VARS.fd"
  chmod u+w "$VM_DIR/OVMF_VARS.fd"
  log="$VM_DIR/install.log"
  : > "$log"
  printf 'Unattended install to %s. Log: %s\n' "$DISK" "$log"
  set +e
  "${QEMU[@]}" \
    -kernel "$bootdir/arch/boot/x86_64/vmlinuz-linux" \
    -initrd "$bootdir/arch/boot/x86_64/initramfs-linux.img" \
    -append "archisobasedir=arch archisosearchuuid=$uuid console=tty0 console=ttyS0,115200 orionix.auto=1" \
    -drive "file=$DISK,if=virtio,format=qcow2" \
    -drive "file=$ISO,media=cdrom,readonly=on" \
    -display none -serial "file:$log" -no-reboot
  rc=$?
  set -e
  printf 'QEMU exit status: %d\n' "$rc"
  tail -25 "$log"
  if grep -qa 'is installed\.' "$log" && [[ $rc -eq 0 ]]; then
    touch "$VM_DIR/.installed"
    printf 'Installed. Start the VM with: vm/run-vm.sh\n'
  else
    printf 'Install did not finish. See %s\n' "$log" >&2
    exit 1
  fi
  exit "$rc"
fi

# ── Normal run ─────────────────────────────────────────────────────────────
if (( DO_INSTALL )); then
  ISO="${ISO:-$(find_iso)}"
  rm -f "$DISK" "$VM_DIR/.installed"
  qemu-img create -f qcow2 "$DISK" "${DISK_SIZE_GB}G" >/dev/null
  cp -f "$OVMF_VARS_TEMPLATE" "$VM_DIR/OVMF_VARS.fd"
  chmod u+w "$VM_DIR/OVMF_VARS.fd"
  INSTALLER_BOOT=1
elif disk_installed; then
  INSTALLER_BOOT=0
  # Start from clean UEFI variables so the installed disk is tried first
  # (a previous installer boot can leave the boot order on CD or PXE).
  cp -f "$OVMF_VARS_TEMPLATE" "$VM_DIR/OVMF_VARS.fd"
  chmod u+w "$VM_DIR/OVMF_VARS.fd"
else
  [[ -f "$DISK" ]] || qemu-img create -f qcow2 "$DISK" "${DISK_SIZE_GB}G" >/dev/null
  if [[ ! -f "$VM_DIR/OVMF_VARS.fd" ]]; then
    cp -f "$OVMF_VARS_TEMPLATE" "$VM_DIR/OVMF_VARS.fd"
    chmod u+w "$VM_DIR/OVMF_VARS.fd"
  fi
  ISO="${ISO:-$(find_iso)}"
  INSTALLER_BOOT=1
fi

if (( INSTALLER_BOOT )); then
  [[ -f "$ISO" ]] || { printf 'ISO not found: %s\n' "$ISO" >&2; exit 1; }
  # UEFI (OVMF) boots the ISO only when it is on a SCSI CD device; a CD on
  # the default bus is skipped and the firmware drops into a PXE loop.
  QEMU+=(
    -drive "file=$DISK,if=virtio,format=qcow2"
    -device virtio-scsi-pci
    -drive "if=none,id=isocd,media=cdrom,readonly=on,file=$ISO"
    -device scsi-cd,drive=isocd
    -boot "once=d,order=c"
  )
else
  QEMU+=(-drive "file=$DISK,if=virtio,format=qcow2")
fi

use_gl=0
case "$GL" in
  on) use_gl=1 ;;
  off) use_gl=0 ;;
  auto)
    if [[ -e /dev/dri/renderD128 && "$DISPLAY_MODE" =~ ^(gtk|sdl)$ ]]; then
      use_gl=1
    fi
    ;;
  *) printf 'run-vm.sh: --gl must be on, off or auto\n' >&2; exit 2 ;;
esac

case "$DISPLAY_MODE" in
  gtk|sdl)
    if (( use_gl )); then
      QEMU+=(-device virtio-vga-gl -display "$DISPLAY_MODE,gl=on")
    else
      QEMU+=(-device virtio-vga -display "$DISPLAY_MODE")
    fi
    ;;
  vnc)
    QEMU+=(-device virtio-vga -display none -vnc 127.0.0.1:7)
    printf 'VNC: 127.0.0.1:5907\n'
    ;;
  none)
    QEMU+=(-device virtio-vga -display none)
    ;;
  *)
    printf 'run-vm.sh: --display must be gtk, sdl, vnc or none\n' >&2
    exit 2
    ;;
esac

if [[ -n "$MONITOR_SOCKET" ]]; then
  rm -f "$MONITOR_SOCKET"
  QEMU+=(-monitor "unix:$MONITOR_SOCKET,server,nowait")
fi

if (( INSTALLER_BOOT )); then
  printf 'Booting Orionix installer (%s)\n' "$ISO"
  printf 'Install to the disk, then reboot. The VM then starts Orionix from disk.\n'
else
  printf 'Booting installed Orionix from %s\n' "$DISK"
fi

exec "${QEMU[@]}"
