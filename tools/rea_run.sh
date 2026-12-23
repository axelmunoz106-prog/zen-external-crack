#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf work && mkdir -p work out
unzip -q ipa/Zen-v1.2.ipa -d work

REA="$REA_CMD"
echo "== ghidra =="
GHIDRA_URL="${GHIDRA_URL:-https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_12.2_build/ghidra_12.2_PUBLIC_20261016.zip}"
if [ ! -d "$HOME/ghidra/ghidra_12.2_PUBLIC" ]; then
  curl -fL -o /tmp/ghidra.zip "$GHIDRA_URL"
  unzip -q /tmp/ghidra.zip -d "$HOME/ghidra"
fi
ANALYZE_HEADLESS=$(find "$HOME/ghidra" -name analyzeHeadless | head -1)
export GHIDRA_INSTALL_DIR=$(dirname "$(dirname "$ANALYZE_HEADLESS")")

git config user.email "github-actions[bot]@users.noreply.github.com"
git config user.name "github-actions[bot]"
python3 -u tools/json_to_txt.py || true
python3 -u tools/decompile.py || true

git add out
git commit -m "Add REA decompilation output [skip ci]" || true
git pull --rebase || true
git push || true
