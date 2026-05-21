#!/usr/bin/env bash
# Download t3mujinpack HaldCLUTs (GPL) and place them under assets/film_luts/.
# Re-run idempotently.
set -euo pipefail

BASE="https://raw.githubusercontent.com/t3mujinpack/t3mujinpack/master/haldcluts"
DEST="assets/film_luts"
mkdir -p "$DEST"

# Actual filenames verified from:
# https://github.com/t3mujinpack/t3mujinpack/tree/master/haldcluts
declare -A MAP=(
  ["s1_01_velvia50.png"]="t3mujinpack - Color Slide - Fuji Velvia 50.png"
  ["s1_02_provia100f.png"]="t3mujinpack - Color Slide - Fuji Provia 100F.png"
  ["s2_01_portra400.png"]="t3mujinpack - Color Negative - Kodak Portra 400.png"
  ["s2_02_ektar100.png"]="t3mujinpack - Color Negative - Kodak Ektar 100.png"
  ["s3_01_trix400.png"]="t3mujinpack - Black and White - Kodak Tri-X 400.png"
)

for local in "${!MAP[@]}"; do
  remote="${MAP[$local]}"
  encoded="$(printf %s "$remote" | sed 's/ /%20/g')"
  echo "Fetching $remote -> $DEST/$local"
  curl -fL --silent --output "$DEST/$local" "$BASE/$encoded"
done

echo "Done. 5 HaldCLUTs placed in $DEST/"
