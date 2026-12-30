using namespace Azure.Storage.Blobs

param($Request, $TriggerMetadata) # $ Source

$vaultUri = $Request.Query.VaultUri
$account = $Request.Query.Account
$target = $Request.Body.Target
$credential = [Azure.Identity.DefaultAzureCredential]::new()

# Key Vault clients
$secrets = [Azure.Security.KeyVault.Secrets.SecretClient]::new([System.Uri]$vaultUri, $credential) # $ Alert
$keys = New-Object Azure.Security.KeyVault.Keys.KeyClient($vaultUri, $credential) # $ Alert
$certs = [Azure.Security.KeyVault.Certificates.CertificateClient]::new([System.Uri]::new("https://$account.vault.azure.net"), $credential) # $ Alert

# Storage clients
$blobService = [Azure.Storage.Blobs.BlobServiceClient]::new([System.Uri]"https://$account.blob.core.windows.net", $credential) # $ Alert
$container = [BlobContainerClient]::new($target, $credential) # $ Alert
$blob = New-Object -TypeName Azure.Storage.Blobs.BlobClient -ArgumentList $target # $ Alert
$queue = [Azure.Storage.Queues.QueueClient]::new($target, $credential) # $ Alert
$share = [Azure.Storage.Files.Shares.ShareClient]::new($target, $credential) # $ Alert
$table = [Azure.Data.Tables.TableServiceClient]::new($target, $credential) # $ Alert

# Other Azure SDK clients
$serviceBus = [Azure.Messaging.ServiceBus.ServiceBusClient]::new($target, $credential) # $ Alert

# GOOD: fixed endpoints
$secrets2 = [Azure.Security.KeyVault.Secrets.SecretClient]::new([System.Uri]"https://contoso.vault.azure.net/", $credential) # GOOD
$blob2 = [Azure.Storage.Blobs.BlobClient]::new([System.Uri]"https://contoso.blob.core.windows.net/files/$($Request.Query.Name)", $credential) # GOOD

# GOOD: user input is not the endpoint
$secretValue = $secrets2.GetSecret($Request.Query.SecretName) # GOOD
$tenantCredential = [Azure.Identity.ClientSecretCredential]::new($Request.Query.Tenant, "client-id", "secret") # GOOD

# Az cmdlets
$ctx = New-AzStorageContext -StorageAccountName $account -UseConnectedAccount # $ Alert
$ctx2 = New-AzStorageContext -BlobEndpoint $target -UseConnectedAccount # $ Alert
$ctx3 = New-AzStorageContext $account -UseConnectedAccount # $ Alert
Get-AzKeyVaultSecret -VaultName $account -Name "AppSecret" -AsPlainText # $ Alert
Set-AzKeyVaultSecret -VaultName $account -Name "AppSecret" -SecretValue $secureValue # $ Alert
Invoke-AzRestMethod -Uri $target -Method GET # $ Alert

# GOOD: Az cmdlets with fixed endpoints
$ctx4 = New-AzStorageContext -StorageAccountName "contoso" -UseConnectedAccount # GOOD
Get-AzKeyVaultSecret -VaultName "contoso" -Name $Request.Query.SecretName -AsPlainText # GOOD
Invoke-AzRestMethod -Path "/subscriptions/$($Request.Query.Sub)/resourceGroups?api-version=2021-04-01" -Method GET # GOOD
