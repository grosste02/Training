---
name: preparer-revue
description: Prépare la relecture de la branche courante de MiniBank - écrit dans .revue/ le diff par rapport à main (commits, modifications non committées, fichiers nouveaux) et la liste des fichiers touchés, pour les agents relecteurs en lecture seule. À utiliser à la fin d'une implémentation, avant /relire, ou quand un relecteur ne trouve pas .revue/diff.patch.
---
# Préparer une relecture

Les relecteurs de l'équipe (`security-reviewer`, `test-reviewer`…) lisent, mais n'exécutent rien : ils ne peuvent pas lancer `git diff`. Ce skill écrit pour eux ce qu'ils doivent relire.

1. Lance [scripts/preparer-revue.sh](scripts/preparer-revue.sh), avec la branche de base en argument si ce n'est pas `main`.
2. Il écrit :
   - `.revue/diff.patch` : tout ce qui change depuis le point de départ de la branche, commits, modifications non committées et fichiers nouveaux compris ;
   - `.revue/fichiers.txt` : un fichier par ligne, précédé de sa nature (`A` ajouté, `M` modifié, `D` supprimé, `R` renommé).
3. Montre la liste des fichiers. Si le script signale que `.revue/` n'est pas ignoré par Git, dis-le à l'humain : la ligne `.revue/` doit être dans `.gitignore`.

Le dossier `.revue/` ne se committe jamais. Le script le réécrit à chaque lancement.
