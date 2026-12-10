#!/usr/bin/env bash
# Hook preToolUse de MiniBank : refuse, avant leur exécution, les actions que l'équipe a interdites.
#   - écrire un secret dans un fichier ;
#   - supprimer récursivement, pousser en force, DROP ou TRUNCATE, kubectl delete ;
#   - committer tant que les tests sont rouges.
# Entrée : l'appel d'outil en JSON sur l'entrée standard. Sortie : un seul objet JSON.
# Chaque refus est aussi écrit dans le journal, hors du dépôt.
# Tester sans Copilot : bash .github/hooks/scripts/garde-fou.sh < appel.json ; echo $?
set -uo pipefail
shopt -s nocasematch

entree=$(cat)
# Un appel illisible est refusé : un garde-fou qui ne comprend pas ne laisse pas passer.
if ! jq -e 'has("toolName")' >/dev/null 2>&1 <<<"$entree"; then
  echo '{"permissionDecision": "deny", "permissionDecisionReason": "Garde-fou : appel illisible, refusé par prudence."}'
  exit 0
fi
outil=$(jq -r '.toolName // ""' <<<"$entree")
# Les arguments arrivent en objet ou en texte JSON, et leurs noms de champs varient selon l'outil.
arguments='.toolArgs | (if type == "string" then (fromjson? // .) else . end)'
# Tous les textes des arguments, quels que soient les noms des champs (chemin, contenu, commande...).
textes=$(jq -r "$arguments | [.. | strings] | join(\"\n\")" <<<"$entree")
# Ce qu'une écriture va produire : le texte remplacé (champs old...) n'en fait pas partie.
ecrit=$(jq -r "$arguments | if type == \"string\" then . else
          [paths(strings) as \$p | select(\$p | map(tostring) | any(test(\"^old\"; \"i\")) | not) | getpath(\$p)]
          | join(\"\n\") end" <<<"$entree")
dossier=$(jq -r '.cwd // "."' <<<"$entree")
journal="${MINIBANK_JOURNAL:-$HOME/.minibank/journal}"

scripts=$(dirname "${BASH_SOURCE[0]}")

refuser() {
  mkdir -p "$journal"
  # Le journal garde les arguments de l'appel refusé, secrets masqués (masquer.jq).
  jq -c -L "$scripts" --arg quand "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg raison "$1" \
     'include "masquer"; {quand: $quand, evenement: "refus", session: .sessionId,
                          agent: (.agentName // .agentType // "principal"), agent_id: (.agentId // null),
                          outil: .toolName, raison: $raison, arguments: arguments_masques}' \
    <<<"$entree" >> "$journal/$(date -u +%Y-%m-%d).jsonl"
  jq -cn --arg raison "$1" '{permissionDecision: "deny", permissionDecisionReason: $raison}'
  exit 0
}

# Limites de mots portables (bash 3.2 de macOS compris) : pas de \b.
d='(^|[^[:alnum:]_])'
f='([^[:alnum:]_]|$)'

# Un secret : une clé privée, un jeton au format connu, ou un nom sensible suivi d'une valeur littérale.
cle_privee='-----BEGIN [A-Z ]*PRIVATE KEY-----'
jeton='(ghp_[[:alnum:]]{36}|github_pat_[[:alnum:]_]{40,}|AKIA[0-9A-Z]{16}|xox[abprs]-[[:alnum:]-]{10,}|sk-[[:alnum:]]{20,})'
affectation="(api[_-]?key|secret|password|passwd|pwd|token)[\"']?[[:space:]]*[:=][[:space:]]*[\"'][^\"'[:space:]\$]{12,}[\"']"
chaine_connexion='(password|pwd)=[^;"[:space:]$]{8,}'

contient_secret() {
  [[ "$1" =~ $cle_privee || "$1" =~ $jeton || "$1" =~ $affectation || "$1" =~ $chaine_connexion ]]
}

sql_destructeur="${d}(drop[[:space:]]+(table|database|schema|role|user)|truncate)${f}"

case "$outil" in
  create|edit)
    if contient_secret "$ecrit"; then
      refuser "Secret détecté dans le contenu écrit : passez par les paramètres Aspire ou les user-secrets, jamais par un fichier du dépôt."
    fi
    ;;

  bash|powershell)
    if [[ "$textes" =~ ${d}rm[[:space:]] ]] \
       && [[ "$textes" =~ [[:space:]](-[[:alpha:]]*r[[:alpha:]]*|--recursive)${f} ]] \
       && [[ "$textes" =~ [[:space:]](-[[:alpha:]]*f[[:alpha:]]*|--force)${f} ]]; then
      refuser "Suppression récursive forcée interdite : supprimez les fichiers nommément, ou demandez à l'humain."
    fi
    if [[ "$textes" =~ ${d}remove-item[[:space:]].*-recurse ]] && [[ "$textes" =~ -force ]]; then
      refuser "Suppression récursive forcée interdite : supprimez les fichiers nommément, ou demandez à l'humain."
    fi
    if [[ "$textes" =~ ${d}git[[:space:]]+push([[:space:]].*)?[[:space:]]((--force(-with-lease)?|-f)${f}|\+[[:alnum:]]) ]]; then
      refuser "Poussée forcée interdite : l'historique partagé ne se réécrit pas."
    fi
    if [[ "$textes" =~ $sql_destructeur ]]; then
      refuser "DROP et TRUNCATE sont interdits à l'agent : une migration relue en PR, ou un humain."
    fi
    if [[ "$textes" =~ ${d}kubectl[[:space:]]+([^|;&]*[[:space:]])?delete${f} ]]; then
      refuser "kubectl delete est interdit à l'agent : demandez à l'humain."
    fi
    if [[ "$textes" =~ ${d}git[[:space:]]+commit${f} ]]; then
      racine=$(git -C "$dossier" rev-parse --show-toplevel 2>/dev/null) || racine="$dossier"
      sortie=$(mktemp)
      trap 'rm -f "$sortie"' EXIT
      # Les tests rapides seulement : le test de bout en bout démarre toute l'application.
      # La durée est bornée ici, sous le délai du hook (120 s) : un hook qui dépasse son délai laisse passer.
      set -m
      (
        cd "$racine" || exit 1
        dotnet build MiniBank.slnx --nologo -v q --disable-build-servers || exit 1
        for projet in tests/*.Tests; do
          [[ -d "$projet" ]] || continue
          [[ "$projet" == *EndToEnd* ]] && continue
          dotnet test --project "$projet" --no-build || exit 1
        done
      ) >"$sortie" 2>&1 &
      tache=$!
      for (( i = 0; i < 100; i++ )); do
        kill -0 "$tache" 2>/dev/null || break
        sleep 1
      done
      if kill -0 "$tache" 2>/dev/null; then
        kill -- "-$tache" 2>/dev/null
        refuser "Commit refusé : les tests n'ont pas fini en 100 secondes. Lancez-les, puis recommencez."
      fi
      wait "$tache"
      statut=$?
      if (( statut != 0 )); then
        # Les premières erreurs de compilation ou les premiers tests en échec, pour que l'agent sache quoi corriger.
        detail="" n=0
        while IFS= read -r ligne && (( n < 3 )); do
          if [[ "$ligne" =~ ^(échec|failed)[[:space:]] || "$ligne" =~ error\ (CS|MSB)[0-9]+ || "$ligne" =~ Failure ]]; then
            detail+="${ligne:0:200} | "
            (( n++ ))
          fi
        done < "$sortie"
        [[ -n "$detail" ]] || detail=$(tail -n 3 "$sortie" | tr '\n' ' ')
        refuser "Commit refusé : la compilation ou les tests sont rouges. Corrigez d'abord. Détail : $detail"
      fi
    fi
    ;;

  *)
    # Outils MCP et autres : pas de SQL destructeur, quel que soit le serveur.
    if [[ "$textes" =~ $sql_destructeur ]]; then
      refuser "DROP et TRUNCATE sont interdits à l'agent, y compris par un serveur MCP."
    fi
    ;;
esac

echo '{}'
