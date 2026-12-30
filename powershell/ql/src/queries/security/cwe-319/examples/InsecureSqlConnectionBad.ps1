# BAD: System.Data.SqlClient does not encrypt by default.
$conn = New-Object System.Data.SqlClient.SqlConnection("Server=db.contoso.com;Database=app;Integrated Security=true")

# BAD: Encryption is explicitly disabled.
$conn = [Microsoft.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Database=app;Encrypt=False")

# BAD: Any server certificate is trusted.
Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" -TrustServerCertificate
