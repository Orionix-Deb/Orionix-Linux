#!/usr/bin/env bash
# Render logo previews on dark and light backgrounds.
set -euo pipefail
cd "$(dirname "$0")/.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

render_logo() {
  local name="$1" color="$2" bg="$3"
  sed "s/currentColor/${color}/g" logo/orionix-logo.svg > "$tmp/logo-${name}.svg"
  sed "s/currentColor/${color}/g" logo/orionix-mark.svg > "$tmp/mark-${name}.svg"
  rsvg-convert -w 980 "$tmp/logo-${name}.svg" -o "$tmp/logo-${name}.png"
  rsvg-convert -w 176 "$tmp/mark-${name}.svg" -o "$tmp/mark-${name}.png"
  magick -size 1280x360 "xc:${bg}" \
    "$tmp/logo-${name}.png" -gravity northwest -geometry +70+84 -composite \
    "$tmp/mark-${name}.png" -gravity northeast -geometry +64+92 -composite \
    -depth 8 -define png:color-type=2 "docs/logo-${name}.png"
}

mkdir -p docs
render_logo dark "#ededed" "#0b0b0b"
render_logo light "#111111" "#f2f2f2"

# Compare against the source image by rendering the SVG at the source's
# measured position (474x104 at +71+179 on a 618x463 canvas).
python3 - <<'PY'
svg = open("logo/orionix-logo.svg").read()
svg = svg.replace('viewBox="0 0 474 104"', 'width="618" height="463" viewBox="0 0 618 463"')
svg = svg.replace('<g fill="currentColor">', '<g fill="#ffffff" transform="translate(71 179)">')
open("/tmp/orionix-positioned.svg", "w").write(svg.replace("currentColor", "#ffffff"))
PY
rsvg-convert /tmp/orionix-positioned.svg -o "$tmp/positioned.png"
magick -size 618x463 "xc:#0c0c0c" "$tmp/positioned.png" -composite -resize 1140x "$tmp/ours.png"
magick logo/orionix-logo-source.png -resize 1140x "$tmp/source.png"
magick -size 1280x760 "xc:#141414" \
  \( "$tmp/source.png" -resize 1140x \) -gravity north -geometry +0+60 -composite \
  \( "$tmp/ours.png" -resize 1140x \) -gravity south -geometry +0+50 -composite \
  -depth 8 -define png:color-type=2 docs/logo-compare-dark.png

echo "wrote docs/logo-dark.png docs/logo-light.png docs/logo-compare-dark.png"
