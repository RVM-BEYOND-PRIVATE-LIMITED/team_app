#!/usr/bin/env bash
# Makes the app's bundled fonts (team_app #156, "Fonts") from the variable
# fonts in the official google/fonts repository (SIL Open Font License 1.1,
# no Reserved Font Names), so the files can be rebuilt and checked.
#
#   cd flutter_app/rvm_team_app
#   tool/subset_fonts.sh <dir>
#
# <dir> holds google/fonts ofl/outfit, ofl/inter, ofl/jetbrainsmono and
# ofl/notosansdevanagari as of commit 06bfe0d62a98375cb09c942fa18e68bd32cff057
# (git blob ids, which `git hash-object` reproduces):
#   outfit/Outfit[wght].ttf                              466d6245f9582df39bf73da91a8b3c938fd061cd
#   outfit/OFL.txt                                       723cd447edee83ed3bb07c3343f478d352aa7440
#   inter/Inter[opsz,wght].ttf                           047c92f6e2212473dc436020afed689527076d44
#   inter/OFL.txt                                        21f6aff961064c2e429f570995e446bcdd555422
#   jetbrainsmono/JetBrainsMono[wght].ttf                aa310be8b717fe3774f9444dd89d5f4101cc6d10
#   jetbrainsmono/OFL.txt                                821a3dac22aff15a1f1c9689a1d79c45bb58ca39
#   notosansdevanagari/NotoSansDevanagari[wdth,wght].ttf 163f04bddc5a96fc523e4080466cac5c588f6594
#   notosansdevanagari/OFL.txt                           cd2cc5c94b4151933eba6ee508e3975274d6fa07
#
# Needs fontTools (pip "fonttools"; 4.46 was used). It is a local tool, not an
# app package.
#
# Weights: only the ones the rvm-ds@1 kit uses (README "Fonts";
# components.html): Outfit 600 (display, h1-h3, stat numbers); Inter 400 to
# 800 (body 500, captions and tiles 600, labels and buttons 700, the avatar
# and active tab 800; 400 is still set by two screens); JetBrains Mono 500
# and 700; Noto Sans Devanagari 500, 600 and 700, the Hindi fallback of every
# family. Flutter picks a static file per weight, so each weight is cut from
# the variable font as its own instance (Inter at opsz 14, its text size;
# Noto at wdth 100).
#
# Characters kept: Latin fonts get Basic Latin, Latin-1 (with the middle dot,
# times and plus-minus signs), General Punctuation (dashes, curly quotes,
# bullet, ellipsis), Arrows, the minus sign and the rupee sign. Noto keeps
# Devanagari, ZWNJ/ZWJ, the dotted circle the shaper shows for a broken
# cluster, and the rupee sign, which Outfit and JetBrains Mono lack (Flutter
# falls back to Noto for it). Layout features: the shaping set fontTools keeps
# by default (kerning, ligatures, marks, the Devanagari conjunct and matra
# features) plus tabular figures (tnum), which the app turns on for clocks
# and amounts; stylistic alternates are dropped. Hinting is dropped.

set -euo pipefail

src=${1:?usage: tool/subset_fonts.sh <dir with the google/fonts family folders>}
out=assets/fonts
licences=$out/licenses
mkdir -p "$licences"

latin='U+0020-007E,U+00A0-00FF,U+2000-206F,U+2190-21FF,U+2212,U+20B9'
devanagari='U+0900-097F,U+200C-200D,U+25CC,U+20B9'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# cut <variable font> <axis pins> <unicodes> <output file>
cut() {
  python3 -I -m fontTools.varLib.instancer "$1" $2 --update-name-table \
    -q -o "$work/instance.ttf"
  python3 -I -m fontTools.subset "$work/instance.ttf" --unicodes="$3" \
    --layout-features+=tnum --name-IDs='*' --no-hinting --notdef-outline \
    --output-file="$out/$4"
  echo "$out/$4: $(wc -c < "$out/$4") bytes"
}

cut "$src/outfit/Outfit[wght].ttf" 'wght=600' "$latin" Outfit-SemiBold.ttf

for w in 400:Regular 500:Medium 600:SemiBold 700:Bold 800:ExtraBold; do
  cut "$src/inter/Inter[opsz,wght].ttf" "opsz=14 wght=${w%%:*}" "$latin" \
    "Inter-${w##*:}.ttf"
done

for w in 500:Medium 700:Bold; do
  cut "$src/jetbrainsmono/JetBrainsMono[wght].ttf" "wght=${w%%:*}" "$latin" \
    "JetBrainsMono-${w##*:}.ttf"
done

for w in 500:Medium 600:SemiBold 700:Bold; do
  cut "$src/notosansdevanagari/NotoSansDevanagari[wdth,wght].ttf" \
    "wdth=100 wght=${w%%:*}" "$devanagari" "NotoSansDevanagari-${w##*:}.ttf"
done

cp "$src/outfit/OFL.txt" "$licences/Outfit-OFL.txt"
cp "$src/inter/OFL.txt" "$licences/Inter-OFL.txt"
cp "$src/jetbrainsmono/OFL.txt" "$licences/JetBrainsMono-OFL.txt"
cp "$src/notosansdevanagari/OFL.txt" "$licences/NotoSansDevanagari-OFL.txt"
