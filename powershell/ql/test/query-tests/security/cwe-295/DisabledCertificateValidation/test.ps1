# ===================================================================
# ========== TRUE POSITIVES (should trigger alert) ==================
# ===================================================================

# --- Web cmdlets with -SkipCertificateCheck ---
Invoke-RestMethod -Uri https://contoso.com -SkipCertificateCheck # $ Alert
Invoke-WebRequest -Uri https://contoso.com -SkipCertificateCheck:$true # $ Alert
irm https://contoso.com -SkipCertificateCheck # $ Alert

# --- WinRM session options that skip CA / CN checks ---
$opt = New-PSSessionOption -SkipCACheck -SkipCNCheck # $ Alert
$wsman = New-WSManSessionOption -SkipCACheck # $ Alert

# --- Always-true ServicePointManager callback ---
[System.Net.ServicePointManager]::ServerCertificateValidationCallback = { $true } # $ Alert
[Net.ServicePointManager]::ServerCertificateValidationCallback = { param($s, $c, $ch, $e) return $true } # $ Alert
[System.Net.ServicePointManager]::ServerCertificateValidationCallback = [System.Net.Security.RemoteCertificateValidationCallback] { $true } # $ Alert
[System.Net.ServicePointManager]::ServerCertificateValidationCallback = { param($s, $c, $ch, $e) $c -ne $null } # $ Alert

# --- Always-true HttpClientHandler callback ---
$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.ServerCertificateCustomValidationCallback = { $true } # $ Alert
$handler.ServerCertificateCustomValidationCallback = [System.Net.Http.HttpClientHandler]::DangerousAcceptAnyServerCertificateValidator # $ Alert

# --- Legacy ICertificatePolicy ---
[System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllCertsPolicy # $ Alert

# ===================================================================
# ========== TRUE NEGATIVES (should NOT trigger alert) ==============
# ===================================================================

Invoke-RestMethod -Uri https://contoso.com # GOOD
Invoke-RestMethod -Uri https://contoso.com -SkipCertificateCheck:$false # GOOD
$opt = New-PSSessionOption -IdleTimeout 600 # GOOD

# Resetting the callback restores default validation.
[System.Net.ServicePointManager]::ServerCertificateValidationCallback = $null # GOOD

# A callback that actually inspects the SSL policy errors.
[System.Net.ServicePointManager]::ServerCertificateValidationCallback = { # GOOD
    param($s, $c, $ch, $errors)
    return $errors -eq [System.Net.Security.SslPolicyErrors]::None
}

# A callback that may reject the certificate.
$handler.ServerCertificateCustomValidationCallback = { # GOOD
    param($m, $c, $ch, $errors)
    if ($c.Thumbprint -eq $pinned) { return $true }
    return $false
}

# Reading the callback is not a write.
$cb = [System.Net.ServicePointManager]::ServerCertificateValidationCallback # GOOD
