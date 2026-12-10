#!/usr/bin/env bash
# Cherche les valeurs sensibles dans les fichiers suivis par Git de MiniBank, avec detect-secrets.
# Affiche le fichier, la ligne et le type de chaque résultat, jamais la valeur elle-même.
# Code de sortie : 0 si rien n'est trouvé, 1 s'il y a des résultats, 2 si l'outil ou le dépôt manque.
# detect-secrets est lancé par uvx (uv) ou, à défaut, par pipx, sans installation permanente.
set -uo pipefail

racine=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "À lancer dans le dépôt MiniBank." >&2; exit 2; }
cd "$racine" || exit 2

if command -v uvx >/dev/null 2>&1; then
  lanceur=(uvx detect-secrets)
elif command -v pipx >/dev/null 2>&1; then
  lanceur=(pipx run detect-secrets)
else
  echo "detect-secrets introuvable : installez uv (uvx) ou pipx." >&2
  exit 2
fi

# Par défaut, detect-secrets n'examine que les fichiers suivis par Git.
if ! rapport=$("${lanceur[@]}" scan 2>/dev/null); then
  echo "detect-secrets a échoué : relancez « ${lanceur[*]} scan » pour lire l'erreur." >&2
  exit 2
fi

nombre=$(jq '[.results[] | length] | add // 0' <<<"$rapport")
jq -r '.results | to_entries[] | .key as $fichier | .value[] | "\($fichier):\(.line_number)\t\(.type)"' <<<"$rapport"

if (( nombre > 0 )); then
  echo "$nombre valeur(s) sensible(s) dans les fichiers suivis par Git."
  exit 1
fi
echo "Aucune valeur sensible dans les fichiers suivis par Git."
