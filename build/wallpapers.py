#!/usr/bin/env python3
"""Stage the Orionix wallpapers and Omarchy themes.

The default wallpaper is branding/wallpapers/orionix-dark.jpg and
orionix-light.jpg (same black-and-white image for both modes). This script
copies them into the Omarchy theme folders and makes the theme previews.
"""

from __future__ import annotations

import pathlib
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
WALL_DIR = ROOT / "branding/wallpapers"
THEMES = {
    "dark": ROOT / "themes/omarchy/orionix-dark",
    "light": ROOT / "themes/omarchy/orionix-light",
}


def main() -> None:
    for mode, theme_dir in THEMES.items():
        jpg_path = WALL_DIR / f"orionix-{mode}.jpg"
        if not jpg_path.exists():
            raise SystemExit(f"missing wallpaper: {jpg_path}")
        bg_dir = theme_dir / "backgrounds"
        bg_dir.mkdir(parents=True, exist_ok=True)
        for old in bg_dir.glob("*"):
            old.unlink()
        shutil.copy2(jpg_path, bg_dir / f"orionix-{mode}.jpg")
        subprocess.run(
            ["magick", str(jpg_path), "-strip", str(theme_dir / "preview.png")],
            check=True,
        )
    print("staged wallpapers and Omarchy themes")


if __name__ == "__main__":
    main()
