using namespace System.Net

# Azure Functions HTTP trigger
param($Request, $TriggerMetadata) # $ Source

$file = $Request.Query.file
$content = Get-Content -Path (Join-Path "C:\home\data" $file) -Raw # $ Alert

$safe = [System.IO.Path]::GetFileName($Request.Query.file)
$content = Get-Content -Path (Join-Path "C:\home\data" $safe) -Raw # GOOD

Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
    StatusCode = [HttpStatusCode]::OK
    Body = $content
})
