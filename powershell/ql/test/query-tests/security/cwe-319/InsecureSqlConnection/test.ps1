# ===================================================================
# ========== TRUE POSITIVES (should trigger alert) ==================
# ===================================================================

# --- System.Data.SqlClient does not encrypt by default ---
$conn = New-Object System.Data.SqlClient.SqlConnection("Server=db.contoso.com;Database=app;Integrated Security=true") # $ Alert
$conn = [System.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Database=app;Integrated Security=true") # $ Alert

$cs = "Server=db.contoso.com;Database=app;Integrated Security=true"
$conn = New-Object -TypeName System.Data.SqlClient.SqlConnection -ArgumentList $cs # $ Alert

# --- Encryption explicitly disabled ---
$conn = [Microsoft.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Database=app;Encrypt=False") # $ Alert
$conn = New-Object System.Data.SqlClient.SqlConnection
$conn.ConnectionString = "Data Source=db.contoso.com;Initial Catalog=app;Encrypt=no" # $ Alert
$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder.Encrypt = $false # $ Alert
Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" -Encrypt Optional # $ Alert
Invoke-Sqlcmd -ConnectionString "Server=db.contoso.com;Database=app;Encrypt=False" -Query "SELECT 1" # $ Alert

# --- Server certificate trusted without validation ---
$conn = [Microsoft.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Encrypt=True;TrustServerCertificate=True") # $ Alert
$builder.TrustServerCertificate = $true # $ Alert
Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" -TrustServerCertificate # $ Alert

# ===================================================================
# ========== TRUE NEGATIVES (should NOT trigger alert) ==============
# ===================================================================

$conn = New-Object System.Data.SqlClient.SqlConnection("Server=db.contoso.com;Database=app;Encrypt=True") # GOOD
$conn = [Microsoft.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Database=app") # GOOD (encrypted by default)
$conn = [Microsoft.Data.SqlClient.SqlConnection]::new("Server=db.contoso.com;Encrypt=Strict") # GOOD
$conn.ConnectionString = "Server=db.contoso.com;Encrypt=true;TrustServerCertificate=false" # GOOD
$builder.Encrypt = $true # GOOD
$builder.TrustServerCertificate = $false # GOOD
Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" # GOOD
Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" -Encrypt Strict # GOOD
Invoke-Sqlcmd -ServerInstance db.contoso.com -Query "SELECT 1" -TrustServerCertificate:$false # GOOD
$other = @{ Encrypt = $false } # GOOD (not a SQL connection object)
