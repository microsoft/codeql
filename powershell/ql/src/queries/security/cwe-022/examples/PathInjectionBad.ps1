# An HTTP-triggered Azure Function that returns the content of a requested report
param($Request, $TriggerMetadata)

$fileName = $Request.Query.file
# BAD: the file name may contain "..\" and escape the reports directory
$content = Get-Content -Path (Join-Path "C:\home\reports" $fileName) -Raw

Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
    StatusCode = [System.Net.HttpStatusCode]::OK
    Body = $content
})
