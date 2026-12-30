# BAD: Every one of these disables server certificate validation.
Invoke-RestMethod -Uri https://api.contoso.com/data -SkipCertificateCheck

[System.Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }

$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.ServerCertificateCustomValidationCallback = [System.Net.Http.HttpClientHandler]::DangerousAcceptAnyServerCertificateValidator

$options = New-PSSessionOption -SkipCACheck -SkipCNCheck
