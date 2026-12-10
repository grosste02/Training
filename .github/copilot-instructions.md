# Code

- Les secrets locaux de MiniBank vivent dans les user-secrets de `src/MiniBank.AppHost`.
  Le paramètre secret `fx-api-key` se pose avec :
  `dotnet user-secrets set "Parameters:fx-api-key" "<valeur>" --project src/MiniBank.AppHost`
