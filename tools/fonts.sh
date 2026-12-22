#!/usr/bin/env bash
# Вебтің иконкалары (Font Awesome 5 Pro). Қаріп ақылы, сондықтан бұл ашық репода тұрмайды: жинау алдында өз админкамыздан алынады.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p assets/fa
for f in fa-light-300 fa-regular-400; do
  [ -s "assets/fa/$f.ttf" ] || curl -fsSL --retry 4 -o "assets/fa/$f.ttf" "${FA_URL:-https://dstb.gprog.kz/assets/pl/fontawesome/webfonts}/$f.ttf"
  # HTML не қате беті емес, шын TrueType екенін тексереміз
  [ "$(head -c 4 "assets/fa/$f.ttf" | od -An -tx1 | tr -d ' \n')" = 00010000 ] || { rm -f "assets/fa/$f.ttf"; echo "$f.ttf қате" >&2; exit 1; }
done
