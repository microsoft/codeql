param($Request, $TriggerMetadata)

$credential = [Azure.Identity.DefaultAzureCredential]::new()

# BAD: the Key Vault endpoint is controlled by the caller
$client = [Azure.Security.KeyVault.Secrets.SecretClient]::new([uri]$Request.Query.vault, $credential)
$secret = $client.GetSecret('db-password')
