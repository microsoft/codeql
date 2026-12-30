# GOOD: Encryption is required and the server certificate is validated.
$conn = New-Object System.Data.SqlClient.SqlConnection("Server=db.contoso.com;Database=app;Integrated Security=true;Encrypt=True")

$conn = [Microsoft.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Database=app;Encrypt=Strict")

Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" -Encrypt Strict
