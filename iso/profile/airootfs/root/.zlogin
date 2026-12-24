# fix for screen readers
if grep -Fqa 'accessibility=' /proc/cmdline &> /dev/null; then
    setopt SINGLE_LINE_ZLE
fi

~/.automated_script.sh

# Orionix: run the installer on the live console.
if [[ -x /usr/local/bin/orionix-install ]]; then
  if grep -Fqa 'orionix.auto=1' /proc/cmdline; then
    # Unattended install (used by vm/run-vm.sh --auto).
    disk=/dev/vda
    for param in $(</proc/cmdline); do
      case "$param" in
        orionix.disk=*) disk="${param#*=}" ;;
      esac
    done
    /usr/local/bin/orionix-install --yes --disk "$disk" --user orionix --password orionix --poweroff >/dev/ttyS0 2>&1 || true
    echo "orionix: installer exited before poweroff" >/dev/ttyS0
    poweroff -f
  elif [[ -t 0 && -t 1 ]]; then
    # Graphical installer first; if the compositor cannot start, fall back to
    # the text installer on this console.
    if [[ -x /usr/local/bin/orionix-gui-start ]] && ! grep -Fqa 'orionix.tui=1' /proc/cmdline; then
      /usr/local/bin/orionix-gui-start
    fi
    /usr/local/bin/orionix-install
  fi
fi
