# GOOD: Rely on the default certificate validation.
Invoke-RestMethod -Uri https://api.contoso.com/data

# GOOD: If custom validation is required, only accept certificates without policy errors
# (or pin a known certificate), and reject everything else.
$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.ServerCertificateCustomValidationCallback = {
    param($message, $certificate, $chain, $errors)
    return $errors -eq [System.Net.Security.SslPolicyErrors]::None
}

$session = New-PSSession -ComputerName server.contoso.com -UseSSL
