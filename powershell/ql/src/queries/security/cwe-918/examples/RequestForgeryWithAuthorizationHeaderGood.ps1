param($Request, $TriggerMetadata)

$token = $env:API_TOKEN

# GOOD: the bearer token is only sent to a fixed host
$result = Invoke-RestMethod -Uri "https://api.contoso.com/items" -Headers @{ Authorization = "Bearer $token" }
