using namespace System.Net.Http

param($Request, $TriggerMetadata) # $ Source

$target = $Request.Query.Url
$token = $env:API_TOKEN

# Web cmdlets with an Authorization header
Invoke-RestMethod -Uri $target -Headers @{ Authorization = "Bearer $token" } # $ Alert
$headers = @{ 'authorization' = "Bearer $token"; Accept = 'application/json' }
Invoke-WebRequest -Uri $target -Headers $headers # $ Alert
$headers2 = @{}
$headers2['Authorization'] = "Bearer $token"
iwr $target -Headers $headers2 # $ Alert
$headers3 = @{}
$headers3.Add("Authorization", "Bearer $token")
irm $target -Headers $headers3 # $ Alert

# Web cmdlets with credentials
$cred = Get-Credential
$secureToken = ConvertTo-SecureString $token -AsPlainText -Force
Invoke-RestMethod -Uri $target -Credential $cred # $ Alert
Invoke-RestMethod -Uri $target -UseDefaultCredentials # $ Alert
Invoke-RestMethod -Uri $target -Authentication Bearer -Token $secureToken # $ Alert

# GOOD: web cmdlets without credentials
Invoke-RestMethod -Uri $target -Headers @{ Accept = 'application/json' } # GOOD
Invoke-RestMethod -Uri $target -UseDefaultCredentials:$false # GOOD
Invoke-RestMethod -Uri $target # GOOD

# GOOD: credentials are sent to a fixed host
Invoke-RestMethod -Uri "https://api.contoso.com/items/$($Request.Query.id)" -Headers @{ Authorization = "Bearer $token" } # GOOD

# HttpClient with an Authorization header
$client = [System.Net.Http.HttpClient]::new()
$client.DefaultRequestHeaders.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new("Bearer", $token)
$client.GetStringAsync($target).Result # $ Alert

$client2 = [HttpClient]::new()
$client2.DefaultRequestHeaders.Add("Authorization", "Bearer $token")
$client2.BaseAddress = $target # $ Alert

$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.UseDefaultCredentials = $true
$client3 = [System.Net.Http.HttpClient]::new($handler)
$client3.GetAsync($target).Result # $ Alert

# GOOD: HttpClient without credentials
$client4 = [System.Net.Http.HttpClient]::new()
$client4.GetStringAsync($target).Result # GOOD

# HttpRequestMessage with an Authorization header
$msg = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, $target) # $ Alert
$msg.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new("Bearer", $token)

# GOOD: HttpRequestMessage without credentials
$msg2 = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, $target) # GOOD
$msg2.Headers.Accept.Add("application/json")

# WebRequest with credentials
$req = [System.Net.WebRequest]::Create($target) # $ Alert
$req.Headers['Authorization'] = "Bearer $token"
$req2 = [System.Net.WebRequest]::Create($target) # $ Alert
$req2.Credentials = [System.Net.CredentialCache]::DefaultCredentials

# GOOD: WebRequest without credentials
$req3 = [System.Net.WebRequest]::Create($target) # GOOD
$req3.Method = "GET"

# WebClient with credentials
$wc = New-Object System.Net.WebClient
$wc.UseDefaultCredentials = $true
$wc.DownloadString($target) # $ Alert
$wc2 = New-Object System.Net.WebClient
$wc2.Headers.Add("Authorization", "Bearer $token")
$wc2.DownloadData($target) # $ Alert

# GOOD: WebClient without credentials, or with credentials explicitly disabled
$wc3 = New-Object System.Net.WebClient
$wc3.DownloadString($target) # GOOD
$wc4 = New-Object System.Net.WebClient
$wc4.UseDefaultCredentials = $false
$wc4.DownloadString($target) # GOOD
