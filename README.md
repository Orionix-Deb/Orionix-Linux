# Orionix

A small Arch-based operating system with one look: monochrome, calm, and
light. It pairs the Hyprland compositor with the Quickshell Rise bar, a dock
built for Orionix, a light and a dark mode, and one monochrome icon set.

Orionix comes as an installer ISO that boots on UEFI and BIOS, installs Arch
Linux to a disk, and sets up the Orionix desktop. You can also run
`./install.sh` on an existing Arch or Omarchy system if you prefer.

No bloat. Nothing is added that you did not ask for: no extra pages, no account system, no database, no background services.

Minimum hardware: x86_64, two CPU cores, 2 GB of RAM (4 GB is comfortable), about 25 GB of free disk space. No GPU is required. A GPU with OpenGL 3.3 or newer gives a smoother screen and lets the login screen blur work.

Website: https://Orionix-Deb.github.io/orionix/  
Download: https://github.com/Orionix-Deb/orionix/releases/latest  
Source for the website: `site/`.

## Screenshots

All screens are captured from the installed system at 1280 x 800.

| Dark desktop | Light mode |
| --- | --- |
| ![Dark desktop](site/assets/screenshots/desktop-dark.webp) | ![Light mode](site/assets/screenshots/desktop-light.webp) |
| Terminal banner | Full-screen launcher |
| ![Terminal banner](site/assets/screenshots/terminal.webp) | ![Launcher](site/assets/screenshots/launcher.webp) |
| Keybind panel | Dock settings |
| ![Keybind panel](site/assets/screenshots/keybinds.webp) | ![Dock settings](site/assets/screenshots/dock-settings.webp) |
| Graphical installer | Login screen |
| ![Graphical installer](site/assets/screenshots/installer.webp) | ![Login screen](site/assets/screenshots/login.webp) |

## Try it in a VM

```sh
# 1. Build the installer ISO (needs archiso; about 6 GB free in out/)
./iso/build-iso.sh

# 2. Boot the ISO in QEMU with a new 24 GB virtual disk
./vm/run-vm.sh --install
```

The VM opens in a window (UEFI firmware, KVM when available, user-mode
networking). The graphical Orionix installer starts on its own: a dark
framed screen with the steps on the left (Time zone, Keyboard layout,
Region, Disk, User, Summary) and the page for the current step on the
right. Pick a time zone, keyboard layout, region and disk, then enter a
user name, computer name and password. The summary shows every choice;
press `Install Orionix` and confirm that the disk will be erased. The
install needs network access to Arch mirrors and takes a few minutes.
When it ends, press `Reboot` and the VM starts Orionix from the virtual
disk. If the graphical session cannot start, the text installer runs on
the console; add `orionix.tui=1` to the kernel command line to force it.

The system boots to the Orionix login screen (Orionix wordmark and password
field). The `--auto` install uses user `orionix`, password `orionix`. It
starts from tty1 auto-login into Hyprland, which shows the login screen.
From another console or over SSH, run `start-hyprland`.

Run `./vm/run-vm.sh` again to boot the installed system. Options:

- `--display vnc` watches headless on `127.0.0.1:5907`.
- `--display none --monitor /tmp/mon.sock` gives a scriptable QEMU monitor.
- `--auto` runs the text installer without a window and logs to `vm/install.log`.
- `--install` erases the VM disk and boots the installer again.

## Install on a real machine

Download the ISO from the releases page:
https://github.com/Orionix-Deb/orionix/releases/latest/download/orionix-2026.12.24-x86_64.iso

Write the ISO to a USB stick, boot it on the target machine, and run the
installer the same way. The installer erases the disk you pick, installs
Arch Linux and the Orionix desktop, and sets up UEFI (systemd-boot) or BIOS
(GRUB) boot.

## What you get

| Part | What it is |
| --- | --- |
| Desktop | Hyprland 0.57 (Lua config): 4 px gaps, 10 px rounding, hairline borders, one ease-out curve for motion |
| Bar | Quickshell Rise (`vendor/quickshell-dots`): workspaces, CPU/MEM, volume, clock, tray, network; switch between the V1 and V2 bar in the bar's control panel (or `qs-barctl switch v1|v2`). The wordmark is the Orionix wordmark |
| Dock | Built-in QML dock on the bottom edge: rounded top corners, square bottom corners; a 3×3 grid button, then pinned Zen Browser and terminal as grayscale app icons with no tile behind them; running apps are added, with tooltips and a small running dot. Right-click an app in the dock or in the launcher to pin or unpin it (`~/.config/orionix/dock.json`). Right-click the dock itself (not an app) for Dock settings: turn `Auto-hide dock` on or off; the dock slides down and comes back when the pointer touches the bottom edge |
| Installer | Graphical installer on the live ISO: dark framed screen, steps on the left, current option page on the right, blurred dune backdrop; collects time zone, keyboard layout, region/language, disk and user, then shows install progress and a Reboot / Power off choice |
| Launcher | Full-screen app grid on `Super + Space`: search field on top, 7 columns of apps below; type to filter, arrows to move, Enter to open, Esc to close |
| Keybindings | Rounded search panel on `Super + K`: search field on top, keys and actions in two columns below; type to filter, arrows to move, Esc or a click outside closes |
| Icons | Every app shows its default icon in grayscale (Zen, foot, mpv, vim, and apps you install later), with the logo detail kept. AppImage apps keep their own icon colors. Apps without a theme icon get a built-in line drawing. `Orionix-Mono-Dark` and `Orionix-Mono-Light` cover folders and places for GTK apps |
| Apps | Essentials only: Zen Browser (default, `Super + B`), foot terminal, mpv video, vim text editor, Nautilus files. Add what you want with pacman |
| Font | Poppins in the terminal, bar, dock, launcher, lock screen and GTK apps |
| Terminal banner | fastfetch with the Orionix sword logo (drawn from `ORIONIX.svg`) runs in every interactive shell; `ORIONIX_NO_FASTFETCH=1` turns it off |
| Light / dark | Two monochrome palettes in `themes/monochrome/`; one command switches the whole desktop |
| Wallpaper | Black-and-white dune wallpaper as the default in both modes. Change it with the wallpaper picker or `orionix-wallpaper PATH`; the theme palette stays the same in both modes |
| Logo | `logo/orionix-logo.svg` and `logo/orionix-mark.svg`, drawn by hand from the supplied image, with `currentColor` |

### Controls

| Keys | Action |
| --- | --- |
| `Super + Return` | Terminal (foot) |
| `Super + Space` | App launcher (Orionix panel; `omarchy-menu` on Omarchy) |
| `Super + K` | Keybindings menu |
| `Super + E` | Files (Nautilus) |
| `Super + B` | Browser (Zen Browser) |
| `Super + Shift + R` | Switch light / dark |
| `Super + L` | Lock (hyprlock) |
| `Super + P` | Screenshot a region to the clipboard |
| `Super + Q` | Close window |
| `Super + 1..9` | Switch workspace |

```sh
orionix-theme dark | light | toggle | status
orionix-wallpaper PATH        # change wallpaper, keep the palette
orionix-wallpaper reset       # back to the theme wallpaper
```

## Files

```
bin/orionix-theme         switch light/dark across Hyprland, foot, GTK, mako, hyprlock, Rise
bin/orionix-icons         build the monochrome icon themes
bin/orionix-session       start dock, bar and session helpers
bin/orionix-launcher      open or close the app launcher panel
bin/orionix-keybinds      open or close the keybindings panel
bin/orionix-wallpaper     change the wallpaper without changing the palette
config/hypr/              hyprland.lua, hypridle.conf
config/foot/              foot.ini
config/fastfetch/         fastfetch config, Orionix ASCII logo and ORIONIX.svg source
config/zen/               Zen Browser launcher and desktop entry
config/quickshell/orionix-dock/       dock QML + fallback drawings
config/quickshell/orionix-launcher/   launcher panel QML + fallback drawings
config/quickshell/orionix-keybinds/   keybindings menu QML
config/quickshell/orionix-installer/  graphical installer QML (live image only)
config/quickshell/bar-wordmark.png  wordmark used in the Rise bar
config/wayland-sessions/  Orionix session entry
themes/monochrome/        palettes; themes/templates/ config templates
themes/omarchy/           Orionix themes for Omarchy systems
icons/src/                icon drawings
logo/, branding/          logo and wallpaper sources
iso/                      archiso profile, text + graphical installer, build-iso.sh
vm/run-vm.sh              QEMU launcher
install.sh, uninstall.sh  install on Arch or Omarchy
```

## Install on Arch or Omarchy

Arch Linux and Arch-based systems only. Run the installer as your normal
user, not root.

```sh
git clone https://github.com/Orionix-Deb/orionix.git
cd orionix
./install.sh --dry-run     # show every step first
./install.sh               # plain Arch: packages, configs, session entry
./install.sh --theme light # or: --theme dark | keep
```

On Omarchy, `install.sh` keeps Omarchy's Hyprland setup and adds the Orionix
themes, icons, dock and Rise bar (only if you do not have Rise yet).

On plain Arch, `install.sh` also downloads Zen Browser (the official Linux
tarball) into `/opt/zen`, sets it as the default browser, installs Poppins
into `~/.local/share/fonts/poppins`, and adds the fastfetch banner to
`~/.bashrc`. On the ISO these are already included, so the install works
without downloading the browser.

## Notes and limits

- The Rise bar is made for Omarchy. On plain Arch its widgets work, but some
  buttons call `omarchy-*` helper commands that do not exist there; those
  buttons do nothing. The wallpaper picker works because Orionix supplies
  `omarchy-theme-bg-set`; it only changes the picture, not the palette. The
  Orionix dock, theme switch and Hyprland binds do not depend on Omarchy.
- `hypridle` and `hyprlock` still use their own `.conf` format; Hyprland
  itself uses `hyprland.lua`.
- GTK apps follow light/dark through GSettings. Nautilus reads the mode when
  it starts, so a mode switch restarts an open Nautilus window; a terminal that
  is already open keeps its old colors until you open a new one. Zen Browser
  follows the GTK theme for its window chrome.
- The login and lock screen show a large Orionix wordmark and a pill field
  with a lock glyph. After three wrong passwords PAM locks the account for
  10 minutes. The same screen shows at boot and on `Super + L`.
- The installer uses the Arch mirrors listed in `iso/mirrorlist` and needs
  network access during install.

## Credits

- Quickshell Rise by HANCORE-linux (MIT): https://github.com/HANCORE-linux/quickshell-dots
- Interface guidance: https://github.com/jakubkrehel/make-interfaces-feel-better
- Arch Linux, Hyprland, Quickshell, and the Arch team's `archiso` tools.

## License

MIT. See `LICENSE`.
