---
name: secrets-aspire
description: Sort une valeur sensible (clé d'API, mot de passe, jeton, chaîne de connexion) des fichiers de MiniBank vers un paramètre Aspire secret et les user-secrets, puis vérifie le dépôt avec detect-secrets. À utiliser pour traiter une issue de secrets, donner une valeur sensible à un service, ou contrôler qu'aucun secret n'est suivi par Git.
---
# Les secrets de MiniBank

Une valeur sensible n'est jamais écrite dans un fichier du dépôt, ni dans un test, ni dans un message de commit. Le garde-fou de l'équipe refuse l'écriture d'une valeur qui y ressemble : lis sa raison au lieu de contourner.

## Démarche

1. **Trouver.** Lance [scripts/scan-secrets.sh](scripts/scan-secrets.sh). Il liste le fichier, la ligne et le type de chaque valeur signalée par detect-secrets, sans afficher les valeurs ; il sort en code 1 s'il en trouve, en code 2 si l'outil manque.
2. **Déclarer** un paramètre secret dans `src/MiniBank.AppHost/AppHost.cs`, nommé en minuscules avec des tirets :

   ```csharp
   var monParametre = builder.AddParameter("<nom-du-parametre>", secret: true);
   ```

3. **Le transmettre** au service qui lit la valeur, par une variable d'environnement qui suit la convention .NET `Section__Cle` :

   ```csharp
   builder.AddProject<Projects.MiniBank_<Service>>("<service>")
       .WithEnvironment("<Section>__<Cle>", monParametre);
   ```

4. **Retirer** la valeur du fichier de configuration. Garde la clé sans valeur, ou supprime-la, selon ce que lit le code.
5. **Les tests.** Un test qui démarre l'AppHost (Aspire.Hosting.Testing) ne lit ni les user-secrets du poste ni ceux de la CI : il fournit lui-même une valeur fictive.

   ```csharp
   var builder = await DistributedApplicationTestingBuilder.CreateAsync<Projects.MiniBank_AppHost>(
       ["Parameters:<nom-du-parametre>=valeur-de-test"], ct);
   ```

6. **La valeur locale.** C'est l'humain qui la pose, une fois par poste, dans son terminal. Rends-lui la commande, sans la valeur :

   ```bash
   dotnet user-secrets set "Parameters:<nom-du-parametre>" "<valeur>" --project src/MiniBank.AppHost
   ```

7. **La documentation.** Rends à l'humain la ligne à ajouter à `.github/copilot-instructions.md` : où vit la valeur locale, et la commande qui la pose.
8. **Vérifier.** Relance le script : il doit finir en code 0.

## Ce que ce skill ne fait jamais

- Lire, afficher ou recopier une valeur sensible, même pour la déplacer : l'humain la reprend lui-même.
- Réécrire l'historique Git. Un secret déjà poussé est compromis : il se révoque chez son émetteur, puis se remplace.
