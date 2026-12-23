#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf work && mkdir -p work out
unzip -q ipa/Zen-v1.2.ipa -d work

REA="$REA_CMD"
echo "== install ghidra =="
GHIDRA_URL=$(curl -sL https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest | grep -oE '"browser_download_url": *"[^"]+"' | grep -iE 'ghidra_[^/]*_PUBLIC_[^/]*\.zip' | head -1 | sed 's/.*"\(http[^"]*\)"/\1/')
curl -sL -o /tmp/ghidra.zip "$GHIDRA_URL"
unzip -q /tmp/ghidra.zip -d "$HOME/ghidra"
ANALYZE_HEADLESS=$(find "$HOME/ghidra" -name analyzeHeadless | head -1)
export GHIDRA_INSTALL_DIR=$(dirname "$(dirname "$ANALYZE_HEADLESS")")

python3 -u tools/json_to_txt.py || true
python3 -u tools/decompile.py || true

git config user.email "github-actions[bot]@users.noreply.github.com"
git config user.name "github-actions[bot]"
git add out
git commit -m "Add REA decompilation output [skip ci]" || true
git push || true
