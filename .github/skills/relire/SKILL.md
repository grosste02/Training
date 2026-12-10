---
name: relire
description: Fait relire les changements de la branche courante de MiniBank par l'agent relecteur actif, sous son angle, sans rien modifier. Commande d'équipe, à lancer avec un agent relecteur (security-reviewer, test-reviewer…), sur appel explicite /relire.
argument-hint: <point à examiner en priorité, facultatif>
disable-model-invocation: true
---
Relis les changements de la branche courante, sous l'angle de ton agent. **Ne modifie aucun fichier.**

1. Lis `.revue/fichiers.txt`, puis `.revue/diff.patch`. S'ils n'existent pas, arrête-toi et demande à l'humain de lancer `bash .github/skills/preparer-revue/scripts/preparer-revue.sh`.
2. Si un point à examiner suit la commande, commence par lui.
3. Lis en entier chaque fichier touché qui relève de ton angle, et ce qu'il appelle directement.
4. Si aucun fichier ne relève de ton angle, réponds « Hors périmètre » en une ligne, et rien d'autre.
5. Sinon, réponds avec le tableau et la dernière ligne que fixent tes consignes d'agent.
