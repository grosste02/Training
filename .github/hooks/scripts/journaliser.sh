#!/usr/bin/env bash
# Hooks postToolUse et postToolUseFailure de MiniBank : une ligne JSON par action de l'agent,
# dans un journal hors du dépôt (jamais committé, jamais dans un diff).
# Dossier : $MINIBANK_JOURNAL, ou ~/.minibank/journal par défaut ; un fichier par jour (UTC).
# Un appel fait par un sous-agent porte aussi agentId, agentType et parentAgentId : le journal les garde,
# pour savoir quel agent a fait quoi. Sans eux, l'appel vient de la session principale.
set -uo pipefail

journal="${MINIBANK_JOURNAL:-$HOME/.minibank/journal}"
mkdir -p "$journal"

# Jamais un secret en clair dans le journal, même lu ou remplacé par l'agent : voir masquer.jq.
jq -c -L "$(dirname "${BASH_SOURCE[0]}")" --arg quand "$(date -u +%Y-%m-%dT%H:%M:%SZ)" 'include "masquer"; {
    quand: $quand,
    evenement: (if has("error") then "echec" else "action" end),
    session: .sessionId,
    agent: (.agentName // .agentType // "principal"),
    agent_id: (.agentId // null),
    parent: (.parentAgentId // null),
    outil: .toolName,
    arguments: arguments_masques,
    resultat: (if has("error") then (.error | tostring) else (.toolResult.textResultForLlm // "") end
               | masquer | .[0:500])
  }' >> "$journal/$(date -u +%Y-%m-%d).jsonl"

echo '{}'
