#!/usr/bin/env bash
# Splits the exported game data into ~90 MB parts and writes parts.nsh for installer_parts.nsi.
# Usage: make_parts.sh <path to IronVanguard.pck>
set -euo pipefail
cd "$(dirname "$0")"
PCK="$1"
V="$(tr -d ' \n' < VERSION)"
rm -rf parts && mkdir -p parts
split -b 90M -d -a 3 --numeric-suffixes=1 "$PCK" "parts/IronVanguard_v${V}_data."
n=$(ls parts | wc -l)
{
  echo "!define PCK_SIZE $(stat -c %s "$PCK")"
  echo "!define NPARTS $n"
  echo "!macro CheckParts"
  for f in parts/*; do echo "  !insertmacro CheckPart \"$(basename "$f")\" $(stat -c %s "$f")"; done
  echo "!macroend"
  src=""
  for f in parts/*; do src="${src}${src:++}\"\$EXEDIR\\$(basename "$f")\""; done
  echo "!define JOIN_SRC '${src}'"
} > parts.nsh
cat parts.nsh
