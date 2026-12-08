# Architecture de MiniBank

Cette documentation décrit les éléments observables dans les projets et le code du dépôt. Les points qui ne peuvent pas être établis à partir de ces sources sont signalés comme restant à confirmer.

## Projets et responsabilités

| Projet | Responsabilité vérifiée |
|---|---|
| `MiniBank.AppHost` | Point de lancement et orchestration Aspire. Déclare les projets Accounts, FxRates, Transfers, Web.Legacy et Gateway, leurs références de service et l'ordre d'attente de Gateway vis-à-vis de Transfers. |
| `MiniBank.Gateway` | Application ASP.NET Core qui configure YARP et la découverte de destinations. Route les requêtes vers Web.Legacy, Accounts, Transfers ou FxRates selon le chemin et, pour certaines routes, la méthode HTTP. |
| `MiniBank.Accounts` | API ASP.NET Core des clients et comptes. Fournit les lectures de clients, comptes et relevés, ainsi que des opérations de débit/crédit utilisées par Transfers. Les clients et comptes sont conservés dans `InMemoryAccountStore` et initialisés depuis `SeedData`. |
| `MiniBank.Transfers` | API et logique métier de création et de consultation des virements. `TransferService` vérifie les comptes, le plafond et le solde, calcule les frais et, si nécessaire, demande un taux à FxRates. Virements et cotations sont conservés dans `InMemoryTransferStore`. |
| `MiniBank.FxRates` | API des devises et taux. `SimulatedFxProvider` produit des données de taux simulées et `ChaosSettings` permet de perturber latence et disponibilité. |
| `MiniBank.ServiceDefaults` | Extensions communes pour la télémétrie OpenTelemetry, les contrôles de santé, la découverte de services, la résilience HTTP et Problem Details. Ce socle est référencé par Gateway, Accounts, Transfers et FxRates. |
| `MiniBank.Web.Legacy` | Ressources du frontend dans `wwwroot` : page HTML, vues, JavaScript et bibliothèques clientes. Le HTML et les scripts montrent une interface AngularJS qui appelle les routes `/api/...`. La configuration complète du serveur qui sert ces fichiers reste à confirmer : aucun `Program.cs` n’est présent dans ce projet. |

## Entrées et composants

- **Démarrage local :** le point d'entrée de l'orchestration est `src/MiniBank.AppHost/AppHost.cs`. Il ajoute et démarre les projets de service.
- **Entrée du trafic applicatif :** `MiniBank.Gateway/Program.cs` configure YARP depuis la section `ReverseProxy` et mappe le proxy. Dans `appsettings.json`, les routes `/api/customers` et `/api/accounts` (GET), `/api/transfers` et `/api/fx` (GET) sont dirigées vers les services correspondants ; la route générique restante va vers `web-legacy`.
- **Entrées des API :** les `Program.cs` de Accounts, Transfers et FxRates ajoutent les paramètres communs, enregistrent leurs services puis mappent leurs groupes d'endpoints. Les principaux composants métier sont `InMemoryAccountStore`, `TransferService`, `InMemoryTransferStore` et `SimulatedFxProvider`.
- **Frontend :** `wwwroot/index.html` charge `app.js`, `services.js` et `controllers.js`. `BankApi` centralise les appels HTTP utilisés par les contrôleurs.

## Flux principaux

1. Le navigateur envoie ses requêtes au Gateway. Les requêtes d'interface correspondent à la route générique vers Web.Legacy ; les routes API configurées par YARP sont envoyées aux services Accounts, Transfers ou FxRates.
2. Le frontend demande les clients, comptes, relevés, historique et taux par `BankApi`. Le formulaire de virement envoie un POST à `/api/transfers`.
3. Pour créer un virement, `TransferService` vérifie le montant et les comptes via `IAccountsClient`, vérifie le plafond à partir de l'historique en mémoire et demande un taux à `IFxRatesClient` si les devises diffèrent. Il demande ensuite le débit du compte source puis le crédit du compte cible via les endpoints internes d'Accounts, enregistre le virement et éventuellement sa cotation, puis publie ses métriques.
4. FxRates expose les taux calculés par `SimulatedFxProvider`. Le code inspecté construit une réponse JSON localement et la désérialise avec Newtonsoft.Json ; aucun appel réseau à un fournisseur FX réel n'est visible.
5. Les stores Accounts et Transfers sont en mémoire et propres à leurs services. Aucune base de données ni mécanisme de persistance entre redémarrages n'est visible. La cohérence/atomicité du débit et du crédit lors d'une défaillance reste à confirmer.

## Technologies et dépendances visibles

- C# et .NET : les projets ciblent `net10.0`; `global.json` fixe le SDK `10.0.100` avec `rollForward` `latestFeature`.
- ASP.NET Core Web SDK et endpoints minimaux pour les services et le Gateway.
- Aspire AppHost SDK `13.6.5` pour l'orchestration déclarée par le projet AppHost.
- YARP (`Yarp.ReverseProxy` `2.3.0`) et `Microsoft.Extensions.ServiceDiscovery.Yarp` pour le reverse proxy et la résolution de destinations.
- Découverte de services via `Microsoft.Extensions.ServiceDiscovery`; résilience HTTP via `Microsoft.Extensions.Http.Resilience`.
- OpenTelemetry (exporteur OTLP, instrumentation ASP.NET Core, HTTP et runtime). L'export OTLP est activé dans le socle commun si `OTEL_EXPORTER_OTLP_ENDPOINT` est configuré.
- Newtonsoft.Json (`12.0.3`) est référencé par FxRates pour sérialiser/désérialiser le payload simulé du fournisseur.
- Frontend JavaScript : AngularJS, avec `ngRoute` et `ngSanitize`, jQuery et Bootstrap apparaissent dans le HTML et les fichiers de `wwwroot/lib`. Les versions exactes des bibliothèques frontend restent à confirmer à partir des sources lues.
- Les données de démonstration sont générées en code par `SeedData` et `DemoHistory`; aucun fournisseur externe, système de stockage persistant ou conteneur n'est utilisé par les implémentations observées. L'existence éventuelle d'autres modes d'exécution ou d'intégrations non représentés dans ce code reste à confirmer.

## Diagramme d'architecture

```mermaid
flowchart LR
    Browser["Navigateur"]
    AppHost["MiniBank.AppHost<br/>orchestration Aspire"]
    Gateway["MiniBank.Gateway<br/>ASP.NET Core + YARP"]
    Web["MiniBank.Web.Legacy<br/>HTML / JavaScript"]
    Accounts["MiniBank.Accounts<br/>API clients et comptes"]
    Transfers["MiniBank.Transfers<br/>API et logique de virements"]
    FxRates["MiniBank.FxRates<br/>API de change"]
    AccountsStore[("InMemoryAccountStore<br/>données en mémoire")]
    TransfersStore[("InMemoryTransferStore<br/>données en mémoire")]
    FxProvider["SimulatedFxProvider"]
    Defaults["MiniBank.ServiceDefaults<br/>OpenTelemetry, santé,<br/>découverte, résilience"]
    Otlp["Collecteur OTLP<br/>(si configuré)"]

    AppHost -. "lance et référence" .-> Gateway
    AppHost -. "lance" .-> Web
    AppHost -. "lance" .-> Accounts
    AppHost -. "lance" .-> Transfers
    AppHost -. "lance" .-> FxRates
    Browser --> Gateway
    Gateway -->|"route générique"| Web
    Gateway -->|"/api/customers, /api/accounts"| Accounts
    Gateway -->|"/api/transfers"| Transfers
    Gateway -->|"/api/fx"| FxRates
    Transfers -->|"lecture, débit, crédit"| Accounts
    Transfers -->|"taux si conversion nécessaire"| FxRates
    Accounts --> AccountsStore
    Transfers --> TransfersStore
    FxRates --> FxProvider
    Gateway -.-> Defaults
    Accounts -.-> Defaults
    Transfers -.-> Defaults
    FxRates -.-> Defaults
    Defaults -. "export conditionnel" .-> Otlp
```

Le diagramme montre les dépendances déclarées dans l'AppHost, les destinations configurées dans Gateway et les appels interservices présents dans Transfers. Le déploiement effectif du collecteur OTLP et le mécanisme de service des fichiers Web.Legacy restent à confirmer.
