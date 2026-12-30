function Get-Data {
    param([string]$Url)
    # GOOD: local script parameters are not remote input
    Invoke-WebRequest -Uri $Url # GOOD
}

$userInput = Read-Host "URL"
Invoke-WebRequest -Uri $userInput # GOOD

# GOOD: data from an outbound web response
$page = Invoke-RestMethod -Uri "https://api.contoso.com/items"
Invoke-RestMethod -Uri $page.nextLink # GOOD

function Invoke-Handler {
    param([Microsoft.Azure.Functions.PowerShellWorker.HttpRequestContext]$Ctx) # $ Source
    Invoke-RestMethod -Uri $Ctx.Query.Target # $ Alert
}
