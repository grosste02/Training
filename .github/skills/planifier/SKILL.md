---
name: planifier
description: Prépare le plan d'une issue de MiniBank au format de l'équipe, sans rien modifier. Commande d'équipe, à lancer avec l'agent planificateur, sur appel explicite /planifier.
argument-hint: <#numéro de l'issue>
disable-model-invocation: true
---
Prépare le plan de l'issue jointe, ou désignée après la commande. Sans issue, demande-la et arrête-toi. **Ne modifie aucun fichier.**

Réponds avec ces sections, dans cet ordre :

1. **Besoin** : une phrase, puis les critères d'acceptation de l'issue, un par ligne.
2. **Fichiers lus** : chaque fichier, et ce que tu y as appris.
3. **Plan** : un tableau à cinq colonnes : n°, fichier, changement, exécutant (`developpeur` ou humain), vérification.
4. **Dépendances** : paquet, version, projet et raison ; ou « Aucune ».
5. **Tests** : le nom de chaque test (`Sujet_condition_resultat`) et ce qu'il vérifie.
6. **Hors périmètre** : ce que tu as remarqué et qui ne relève pas de l'issue.
7. **Décisions à prendre** : chaque question que l'issue ne tranche pas, avec ta recommandation.

Termine par la ligne : « Plan prêt : à valider avant /implementer. »
