# Quickshell Rise (vendored)

Orionix uses the Quickshell Rise bar from
[HANCORE-linux/quickshell-dots](https://github.com/HANCORE-linux/quickshell-dots),
licensed under the MIT License (see LICENSE in this folder).

- Upstream commit: d0896fc532a216b281951157563ff34092b91a0a
- Files kept: the integrated V1/V2 shell payload (`versions/V1`), `scripts/qs-barctl`,
  `hooks/50-quickshell-bar.sh`, and `contrib/post-boot.d/quickshell-rise`.
- Orionix does not patch these files. The palette reaches the bar through
  Omarchy's current-theme `colors.toml` (on Omarchy) or through the
  compatibility path `~/.config/omarchy/current/theme/colors.toml` that
  `orionix-theme` maintains on plain Arch.
