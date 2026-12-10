#!/usr/bin/env bash
# Écrit dans .revue/ ce que les relecteurs doivent lire, eux qui n'exécutent rien :
#   .revue/diff.patch    tout ce qui change depuis le point de départ de la branche (commits,
#                        modifications non committées, fichiers nouveaux) ;
#   .revue/fichiers.txt  la nature et le chemin de chaque fichier touché.
# Usage : bash .github/skills/preparer-revue/scripts/preparer-revue.sh [branche de base, main par défaut]
set -uo pipefail

racine=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "À lancer dans le dépôt MiniBank." >&2; exit 1; }
cd "$racine" || exit 1

base="${1:-main}"
if ! git rev-parse --verify --quiet "$base" >/dev/null; then
  echo "Branche de base introuvable : $base" >&2
  exit 1
fi
depart=$(git merge-base "$base" HEAD)

mkdir -p .revue
if ! git check-ignore -q .revue/diff.patch; then
  echo "Attention : .revue/ n'est pas ignoré par Git. Ajoutez la ligne « .revue/ » au .gitignore." >&2
fi

# Les fichiers nouveaux, non suivis, hors des dossiers de travail des agents.
nouveaux() {
  git ls-files --others --exclude-standard -- . ':(exclude).revue' ':(exclude).orchestration'
}

{
  git diff "$depart"
  nouveaux | while IFS= read -r fichier; do
    git diff --no-index -- /dev/null "$fichier"
  done
} > .revue/diff.patch

{
  git diff --name-status "$depart"
  nouveaux | awk '{ print "A\t" $0 }'
} > .revue/fichiers.txt

echo "Diff de la branche $(git branch --show-current) depuis $base : .revue/diff.patch ($(wc -l < .revue/diff.patch | tr -d ' ') lignes)."
echo "Fichiers touchés (.revue/fichiers.txt) :"
cat .revue/fichiers.txt
