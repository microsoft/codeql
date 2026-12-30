param($Request, $TriggerMetadata)

$token = $env:API_TOKEN

# BAD: the bearer token is sent to a URL controlled by the caller
$result = Invoke-RestMethod -Uri $Request.Query.callback -Headers @{ Authorization = "Bearer $token" }
