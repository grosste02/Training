#!/usr/bin/env bash
# Hook preToolUse propre à l'agent developpeur : il est déclaré dans l'en-tête de l'agent (champ hooks),
# et ne s'exécute que lorsque cet agent travaille. Il s'ajoute au garde-fou de l'équipe, sans le remplacer.
#   - Le développeur écrit dans le code, les tests, la documentation et les fichiers de la solution.
#   - Il n'écrit jamais dans l'outillage de l'équipe (.github/ : instructions, agents, skills, hooks, workflows),
#     ni dans .mcp.json, ni hors du dépôt.
# Entrée : l'appel d'outil en JSON sur l'entrée standard. Sortie : un seul objet JSON.
# Tester sans Copilot : bash .github/hooks/scripts/perimetre-developpeur.sh < appel.json
set -uo pipefail
shopt -s nocasematch

entree=$(cat)
# Un appel illisible est refusé : un garde-fou qui ne comprend pas ne laisse pas passer.
if ! jq -e 'has("toolName")' >/dev/null 2>&1 <<<"$entree"; then
  echo '{"permissionDecision": "deny", "permissionDecisionReason": "Périmètre du développeur : appel illisible, refusé par prudence."}'
  exit 0
fi

outil=$(jq -r '.toolName // ""' <<<"$entree")
arguments='.toolArgs | (if type == "string" then (fromjson? // .) else . end)'
dossier=$(jq -r '.cwd // "."' <<<"$entree")
# Chemins physiques : sur macOS, /tmp et /private/tmp désignent le même dossier.
dossier=$(cd "$dossier" 2>/dev/null && pwd -P) || dossier=$(pwd -P)
journal="${MINIBANK_JOURNAL:-$HOME/.minibank/journal}"
scripts=$(dirname "${BASH_SOURCE[0]}")
racine=$(cd "$scripts/../../.." 2>/dev/null && pwd -P) || racine="$dossier"

refuser() {
  mkdir -p "$journal"
  jq -c -L "$scripts" --arg quand "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg raison "$1" \
     'include "masquer"; {quand: $quand, evenement: "refus", session: .sessionId, agent: "developpeur",
                          agent_id: (.agentId // null), outil: .toolName, raison: $raison, arguments: arguments_masques}' \
    <<<"$entree" >> "$journal/$(date -u +%Y-%m-%d).jsonl"
  jq -cn --arg raison "$1" '{permissionDecision: "deny", permissionDecisionReason: $raison}'
  exit 0
}

# Ce que le développeur a le droit d'écrire, en chemin relatif à la racine du dépôt.
autorise='^(src/|tests/|docs/|scripts/|load/|Directory\.Packages\.props$|Directory\.Build\.props$|MiniBank\.slnx$|global\.json$|dotnet-tools\.json$|\.config/dotnet-tools\.json$|\.gitignore$|README\.md$)'

# Un chemin, absolu ou relatif au dossier de l'appel, ramené à la racine du dépôt.
# Sortie : le chemin relatif, ou « HORS-DU-DEPOT » s'il en sort. Le plus long début de chemin qui existe
# est résolu par le système (liens symboliques compris) ; le reste, pas encore créé, est normalisé par jq.
relatif() {
  local p="$1" tete reste=""
  [[ "$p" == /* ]] || p="$dossier/$p"
  tete="$p"
  while [[ ! -d "$tete" ]]; do
    reste="/$(basename "$tete")$reste"
    tete=$(dirname "$tete")
  done
  p="$(cd "$tete" && pwd -P)$reste"
  if [[ "$p" == "$racine" ]]; then
    echo "."
  elif [[ "$p" == "$racine/"* ]]; then
    echo "${p:${#racine}+1}"
  else
    echo "HORS-DU-DEPOT"
  fi
}

verifier_chemin() {
  local chemin
  chemin=$(relatif "$1")
  if [[ "$chemin" == "HORS-DU-DEPOT" ]]; then
    refuser "Périmètre du développeur : $1 est hors du dépôt. Demandez à l'humain."
  fi
  if [[ "$chemin" =~ ^\.github(/|$) ]]; then
    refuser "Périmètre du développeur : $chemin fait partie de l'outillage de l'équipe (.github/). Rendez à l'humain le texte à y mettre."
  fi
  if [[ ! "$chemin" =~ $autorise ]]; then
    refuser "Périmètre du développeur : $chemin est hors des dossiers permis (src/, tests/, docs/, scripts/ et fichiers de la solution). Demandez à l'humain."
  fi
}

case "$outil" in
  create|edit|write|str_replace_editor|multi_edit)
    # Les noms des champs ne sont pas documentés : on prend tous ceux qui désignent un fichier.
    chemins=$(jq -r "$arguments | [paths(strings) as \$p
                | select(\$p[-1] | tostring | test(\"^(path|file_?path|file_?name|target_?file)\$\"; \"i\"))
                | getpath(\$p)] | .[]" <<<"$entree" 2>/dev/null)
    if [[ -z "$chemins" ]]; then
      champs=$(jq -r "$arguments | if type == \"object\" then (keys | join(\", \")) else \"texte\" end" <<<"$entree" 2>/dev/null)
      refuser "Périmètre du développeur : aucun chemin de fichier trouvé dans l'appel (champs : $champs). Signalez-le à l'humain."
    fi
    while IFS= read -r chemin; do
      [[ -n "$chemin" ]] && verifier_chemin "$chemin"
    done <<<"$chemins"
    ;;

  apply_patch)
    # Une écriture par patch : chaque fichier ajouté, modifié, supprimé ou renommé est vérifié.
    patch=$(jq -r "$arguments | if type == \"string\" then . else ([.. | strings] | join(\"\n\")) end" <<<"$entree")
    trouve=0
    while IFS= read -r ligne; do
      if [[ "$ligne" =~ ^\*\*\*\ (Add|Update|Delete)\ File:\ (.+)$ || "$ligne" =~ ^\*\*\*\ Move\ to:\ (.+)$ ]]; then
        chemin="${BASH_REMATCH[${#BASH_REMATCH[@]}-1]}"
        trouve=1
        verifier_chemin "$chemin"
      fi
    done <<<"$patch"
    (( trouve == 1 )) || refuser "Périmètre du développeur : patch sans fichier reconnaissable. Signalez-le à l'humain."
    ;;

  bash|powershell)
    # Une commande qui écrit dans .github/ ou dans .mcp.json : redirection vers ces chemins, ou commande d'écriture
    # (copie, déplacement, suppression, édition sur place) dans une ligne qui les nomme. Lire reste permis.
    # Copier un gabarit depuis .github/ vers tests/ reste permis : seule la destination compte.
    commande=$(jq -r "$arguments | [.. | strings] | join(\"\n\")" <<<"$entree")
    c='(\.github|\.mcp\.json)'     # la cible protégée
    s='[^;&|]*'                     # la suite d'une même commande, jusqu'au prochain ; & ou |
    motifs=(
      "[>][[:space:]]*[^[:space:]]*$c"                                                   # redirection vers la cible
      "(^|[^[:alnum:]_-])(tee|rm|rmdir|touch|chmod|truncate|mkdir|unlink)[[:space:]]$s$c" # écriture ou suppression
      "(^|[^[:alnum:]_-])(sed|perl)[[:space:]]+-[[:alpha:]]*i$s$c"                       # édition sur place
      "git[[:space:]]+(checkout|restore|rm|mv|apply)$s$c"                                # Git qui réécrit des fichiers
      "(^|[^[:alnum:]_-])(cp|mv|install|ln)[[:space:]]$s[[:space:]][^[:space:];&|]*$c[^[:space:];&|]*[[:space:]]*(\$|[;&|])"  # destination
      "(set-content|add-content|out-file|new-item|remove-item|copy-item|move-item)$s$c" # PowerShell
    )
    for motif in "${motifs[@]}"; do
      if [[ "$commande" =~ $motif ]]; then
        refuser "Périmètre du développeur : cette commande modifierait .github/ ou .mcp.json, l'outillage de l'équipe. Demandez à l'humain."
      fi
    done
    ;;
esac

echo '{}'
