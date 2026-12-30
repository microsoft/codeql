param($Request, $TriggerMetadata)

$credential = [Azure.Identity.DefaultAzureCredential]::new()

# GOOD: the Key Vault endpoint comes from configuration
$client = [Azure.Security.KeyVault.Secrets.SecretClient]::new([uri]$env:KEY_VAULT_URI, $credential)
$secret = $client.GetSecret('db-password')
