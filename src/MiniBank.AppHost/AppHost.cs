var builder = DistributedApplication.CreateBuilder(args);

// Seul le Gateway sert l'application complète (frontend et /api). Les adresses directes des autres
// services restent visibles dans le détail de chaque ressource, pas dans la liste du tableau de bord.
var fxApiKey = builder.AddParameter("fx-api-key", secret: true);

var fxRates = builder.AddProject<Projects.MiniBank_FxRates>("fxrates")
    .WithEnvironment("FxProvider__ApiKey", fxApiKey)
    .WithUrlForEndpoint("http", url => url.DisplayLocation = UrlDisplayLocation.DetailsOnly);

var accountsDb = builder.AddPostgres("accountsdb")
    .WithDataVolume("minibank-accountsdb")
    .AddDatabase("accounts");

var accounts = builder.AddProject<Projects.MiniBank_Accounts>("accounts")
    .WithReference(accountsDb)
    .WaitFor(accountsDb)
    .WithUrlForEndpoint("http", url => url.DisplayLocation = UrlDisplayLocation.DetailsOnly);

var transfers = builder.AddProject<Projects.MiniBank_Transfers>("transfers")
    .WithReference(accounts)
    .WithReference(fxRates)
    .WithUrlForEndpoint("http", url => url.DisplayLocation = UrlDisplayLocation.DetailsOnly);

var webLegacy = builder.AddProject<Projects.MiniBank_Web_Legacy>("web-legacy")
    .WithUrlForEndpoint("http", url => url.DisplayLocation = UrlDisplayLocation.DetailsOnly);

builder.AddProject<Projects.MiniBank_Gateway>("gateway")
    .WithReference(accounts)
    .WithReference(transfers)
    .WithReference(fxRates)
    .WithReference(webLegacy)
    .WaitFor(transfers)
    .WithExternalHttpEndpoints()
    .WithUrlForEndpoint("http", url => url.DisplayText = "MiniBank (frontend et API)");

builder.Build().Run();
