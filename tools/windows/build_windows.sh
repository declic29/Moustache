#!/usr/bin/env bash
# tools/windows/build_windows.sh — Fabrique la version Windows de « Moustache et La Patte Du Destin »
# (24/12/2026) : un installateur Windows « Moustache-Installation.exe ».
#   1. moustache.love (main.lua, conf.lua, src, data, assets) ;
#   2. LÖVE 11.5 pour Windows 64 bits, téléchargé, avec l'icône de Moustache et le nom du jeu
#      (tools/windows/set_icon.js) ;
#   3. exécutable « fusionné » Moustache.exe = love.exe + moustache.love (le jeu se lance tout seul) ;
#   4. installateur NSIS (tools/windows/installer.nsi) : pages en français, logo Oxy Game, raccourcis
#      Bureau et menu Démarrer, désinstallation depuis les Paramètres de Windows.
# Fonctionne sous Linux (GitHub Actions, ubuntu) : il faut zip, curl, unzip, node (22 ou plus), npm et
# makensis (paquet « nsis »).
# Usage, depuis la racine du projet : bash tools/windows/build_windows.sh [version, ex. 1.0.0] [dossier de sortie]
set -euo pipefail

VERSION="${1:-1.0.0}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${2:-dist}"
case "$OUT" in /*) ;; *) OUT="$ROOT/$OUT" ;; esac # dossier de sortie : absolu ou relatif au projet
WORK="$OUT/windows-work"
LOVE_URL="https://github.com/love2d/love/releases/download/11.5/love-11.5-win64.zip"

rm -rf "$WORK"
mkdir -p "$WORK/app" "$OUT"

echo "1/4 moustache.love"
(cd "$ROOT" && zip -q -r -9 "$WORK/moustache.love" main.lua conf.lua src data assets)

echo "2/4 LÖVE 11.5 pour Windows"
curl -sSL -o "$WORK/love.zip" "$LOVE_URL"
unzip -q "$WORK/love.zip" -d "$WORK"
LOVE_DIR="$WORK/love-11.5-win64"
(cd "$ROOT/tools/windows" && npm install --silent --no-audit --no-fund)
node "$ROOT/tools/windows/set_icon.js" "$LOVE_DIR/love.exe" "$ROOT/tools/windows/moustache.ico" \
  "$WORK/love-icon.exe" "$VERSION.0"

echo "3/4 Moustache.exe"
cat "$WORK/love-icon.exe" "$WORK/moustache.love" > "$WORK/app/Moustache.exe"
for f in love.dll lua51.dll SDL2.dll OpenAL32.dll mpg123.dll msvcp120.dll msvcr120.dll; do
  cp "$LOVE_DIR/$f" "$WORK/app/"
done
cp "$LOVE_DIR/license.txt" "$WORK/app/Licence-LOVE.txt"
cp "$ROOT/assets/LICENSES.md" "$WORK/app/Licences-sons-et-images.md"

echo "4/4 installateur"
makensis -V2 -DVERSION="$VERSION" -DAPPDIR="$WORK/app" -DOUTFILE="$OUT/Moustache-Installation.exe" \
  "$ROOT/tools/windows/installer.nsi"
echo "OK : $OUT/Moustache-Installation.exe"
