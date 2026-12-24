#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="orionix"
iso_label="ORIONIX_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Orionix"
iso_application="Orionix Installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/root/.gnupg"]="0:0:700"
  ["/usr/local/bin/orionix-install"]="0:0:755"
  ["/usr/local/bin/orionix-gui-start"]="0:0:755"
  ["/usr/local/bin/orionix-probe"]="0:0:755"
  ["/usr/local/lib/orionix/target-setup.sh"]="0:0:755"
)
