#!/usr/bin/env python3
"""Build the Orionix wordmark used in the Quickshell Rise bar.

The bar draws its launcher wordmark from a white-on-transparent PNG and tints
it with the theme color. Replaces Rise's default "OMARCHY" asset (656x192)
on Orionix installs of the bar.

Usage: build/bar-logo.py   ->  config/quickshell/bar-wordmark.png
"""
import pathlib
import re
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOGO = ROOT / "logo/orionix-logo.svg"
OUT = ROOT / "config/quickshell/bar-wordmark.png"

inner = LOGO.read_text()
inner = re.sub(r"^.*?<svg[^>]*>", "", inner, flags=re.S).replace("</svg>", "")

svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="656" height="192" viewBox="0 0 656 192">
  <svg x="28" y="30" width="600" height="132" viewBox="0 0 474 104" color="#ffffff">{inner}</svg>
</svg>
"""

with tempfile.NamedTemporaryFile("w", suffix=".svg") as tmp:
    tmp.write(svg)
    tmp.flush()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["rsvg-convert", "-w", "656", "-h", "192", tmp.name, "-o", str(OUT)], check=True)

print(OUT.relative_to(ROOT))
