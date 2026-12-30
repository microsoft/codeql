using namespace System.Net

param($Request, $TriggerMetadata)

# BAD: the target URL is fully controlled by the caller
$response = Invoke-WebRequest -Uri $Request.Query.url -UseBasicParsing

Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
    StatusCode = [HttpStatusCode]::OK
    Body = $response.Content
})
