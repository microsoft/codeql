using namespace System.Net
using namespace System.Net.Http

param($Request, $TriggerMetadata) # $ Source

$target = $Request.Query.Url
$body = $Request.Body
$fromHeader = $Request.Headers['X-Target']

# Web cmdlets
Invoke-WebRequest -Uri $target # $ Alert
Invoke-WebRequest $target -Method Get # $ Alert
Invoke-RestMethod -Uri $body.callbackUrl -Method Post -Body '{}' # $ Alert
iwr $fromHeader # $ Alert
irm -Uri $Request.Params.endpoint # $ Alert
Invoke-RestMethod -Uri "https://$target/api/values" # $ Alert
Invoke-RestMethod -Uri ("http://" + $target + "/api") # $ Alert
Invoke-RestMethod -Uri $target.Trim() # $ Alert
Invoke-WebRequest -Uri ([System.Uri]::new($target)) # $ Alert
Invoke-WebRequest -Uri ([uri]$target) # $ Alert

# WebRequest
$req = [System.Net.WebRequest]::Create($target) # $ Alert
$req2 = [System.Net.HttpWebRequest]::CreateHttp("$target") # $ Alert
$req3 = [WebRequest]::Create($target) # $ Alert

# HttpClient
$client = [System.Net.Http.HttpClient]::new()
$client.GetStringAsync($target).Result # $ Alert
$client.GetAsync($target).Result # $ Alert
$client.PostAsync($target, $null).Result # $ Alert
$client2 = New-Object System.Net.Http.HttpClient
$client2.BaseAddress = [Uri]$target # $ Alert
$client3 = [HttpClient]::new()
$client3.DeleteAsync($target) # $ Alert

# HttpRequestMessage
$msg = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, $target) # $ Alert
$msg2 = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Get, $target) # $ Alert
$msg3 = [HttpRequestMessage]::new()
$msg3.RequestUri = $target # $ Alert

# WebClient
$wc = New-Object System.Net.WebClient
$wc.DownloadString($target) # $ Alert
$wc.DownloadFile($target, "C:\temp\out.bin") # $ Alert
(New-Object Net.WebClient).DownloadData($target) # $ Alert
$wc.UploadString($target, "data") # $ Alert
$wc.OpenRead($target) # $ Alert
$wc.BaseAddress = $target # $ Alert

# GOOD: user input only affects the path or query of a fixed host
Invoke-RestMethod -Uri "https://api.contoso.com/items/$($Request.Query.id)" # GOOD
Invoke-RestMethod -Uri ("https://api.contoso.com/items?id=" + $Request.Query.id) # GOOD
Invoke-RestMethod -Uri ("https://api.contoso.com/items/{0}" -f $Request.Query.id) # GOOD

# GOOD: constant URL
Invoke-WebRequest -Uri "https://api.contoso.com/status" # GOOD
$client.GetStringAsync("https://api.contoso.com/status") # GOOD

# GOOD: user input is not part of the URL
Invoke-RestMethod -Uri "https://api.contoso.com/items" -Method Post -Body $body # GOOD
$wc.UploadString("https://api.contoso.com/items", $body) # GOOD

# GOOD: allow-list checks
$allowedHosts = @("api.contoso.com", "api.fabrikam.com")
$uri = [System.Uri]$target
if ($allowedHosts -contains $uri.Host) {
    Invoke-WebRequest -Uri $uri # GOOD
}
if ($target -in $allowedHosts) {
    Invoke-WebRequest -Uri $target # GOOD
}

# GOOD: File.OpenRead is not a web request
[System.IO.File]::OpenRead($target) # GOOD
