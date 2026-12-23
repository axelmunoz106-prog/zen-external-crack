#!/usr/bin/env bash
set -uo pipefail
BASE="http://160.236.59.84:5000"
for k in FREEFIRE ZEN TEST ADMIN FREE premium123; do
  echo "=== verify key=$k ==="
  curl -sS -m 20 -i "$BASE/verify?key=$k&device=TEST123&model=iPhone&ios=16.0" 2>&1 | head -c 2000
  echo
done
echo "=== config unsigned ==="
curl -sS -m 20 -i "$BASE/config?device=TEST123&t=1700000000" 2>&1 | head -c 2000
echo
echo "=== ping unsigned ==="
curl -sS -m 20 -i "$BASE/api/usage/ping" 2>&1 | head -c 1500
echo
echo "=== root ==="
curl -sS -m 20 -i "$BASE/" 2>&1 | head -c 1500
echo
