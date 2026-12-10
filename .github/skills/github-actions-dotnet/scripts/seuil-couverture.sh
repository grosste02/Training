#!/usr/bin/env bash
set -euo pipefail

seuil=${1:-0.70}
rapport=${2:-TestResults/transfers.cobertura.xml}

taux=$(grep -o '<package line-rate="[0-9.]*"[^>]*name="MiniBank.Transfers"' "$rapport" \
  | sed -E 's/.*line-rate="([0-9.]*)".*/\1/')

if [[ -z "$taux" ]]; then
  echo "Couverture MiniBank.Transfers introuvable dans $rapport." >&2
  exit 1
fi

echo "Couverture de lignes de MiniBank.Transfers : $taux (seuil $seuil)"
awk -v t="$taux" -v s="$seuil" 'BEGIN { exit !(t >= s) }' || {
  echo "Couverture sous le seuil." >&2
  exit 1
}
