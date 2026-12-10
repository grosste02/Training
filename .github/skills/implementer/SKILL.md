---
name: implementer
description: Applique un plan validé de MiniBank, étape par étape, vérifie, puis prépare la relecture. Commande d'équipe, à lancer avec l'agent developpeur, sur appel explicite /implementer.
argument-hint: <numéro de l'issue>, puis le plan validé
disable-model-invocation: true
---
Applique le plan validé qui suit la commande, pour l'issue dont le numéro est donné. Sans plan, demande-le et arrête-toi.

1. **L'état.** Montre la branche courante et `git status --short`. Sur `main`, arrête-toi et demande de créer la branche de l'issue.
2. **Les étapes.** Exécute, dans l'ordre, les étapes dont tu es l'exécutant. Pour une étape de l'humain, rends le texte ou la commande à lancer, sans l'exécuter.
3. **Le build.** Après chaque étape qui touche du code : `dotnet build MiniBank.slnx`. S'il échoue, corrige avant de passer à l'étape suivante.
4. **Les secrets.** Si un fichier de configuration ou de paramètres a changé, lance `bash .github/skills/secrets-aspire/scripts/scan-secrets.sh` : il doit finir en code 0.
5. **Les tests.** `dotnet test --solution MiniBank.slnx` : tous verts.
6. **La relecture.** Lance `bash .github/skills/preparer-revue/scripts/preparer-revue.sh`.
7. **Le compte rendu.** Les étapes faites, les fichiers modifiés, chaque commande et son résultat, les étapes laissées à l'humain, les écarts au plan et leur raison.

Ne committe pas et ne pousse pas. Termine par la suite : `/relire` avec `security-reviewer`, puis avec `test-reviewer`, puis `/ship <numéro>`.
