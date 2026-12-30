$response = Invoke-RestMethod -Uri "https://example.com/api/file" # $ Source
$name = $response.fileName

# Cmdlets reading from a path
Get-Content -Path $name # $ Alert
Get-Content $name # $ Alert
gc -LiteralPath $name # $ Alert
cat $name # $ Alert
Get-ChildItem -Path $name # $ Alert
Get-Item $name # $ Alert
Import-Csv -Path $name # $ Alert
Import-Clixml $name # $ Alert

# Cmdlets writing to a path
Set-Content -Path $name -Value "data" # $ Alert
Add-Content $name "data" # $ Alert
"data" | Out-File -FilePath $name # $ Alert
"data" | Out-File $name # $ Alert
Remove-Item -Path $name # $ Alert
del $name # $ Alert
Copy-Item -Path "C:\safe\file.txt" -Destination $name # $ Alert
Copy-Item "C:\safe\file.txt" $name # $ Alert
Move-Item -Path $name -Destination "C:\safe\file.txt" # $ Alert
New-Item -ItemType File -Path $name # $ Alert
Get-Process | Export-Csv -Path $name # $ Alert
Get-Process | Export-Clixml -Path $name # $ Alert
Expand-Archive -Path "C:\safe\archive.zip" -DestinationPath $name # $ Alert
Invoke-WebRequest -Uri "https://example.com/file" -OutFile $name # $ Alert

# Path manipulation keeps the taint
$full = Join-Path "C:\uploads" $name
Get-Content $full # $ Alert
$combined = [System.IO.Path]::Combine("C:\uploads", $name)
Get-Content $combined # $ Alert
Get-Content "C:\uploads\$name" # $ Alert
Get-Content ("C:\uploads\" + $name) # $ Alert
$normalized = [System.IO.Path]::GetFullPath($combined)
Get-Content $normalized # $ Alert

# .NET file system APIs
[System.IO.File]::ReadAllText($name) # $ Alert
[IO.File]::WriteAllText($name, "data") # $ Alert
[System.IO.File]::AppendAllText($name, "data") # $ Alert
[System.IO.File]::Delete($name) # $ Alert
[System.IO.File]::Copy("C:\safe\file.txt", $name) # $ Alert
[System.IO.File]::Exists($name) # GOOD: not a file access
[System.IO.Directory]::CreateDirectory($name) # $ Alert
[System.IO.Directory]::GetFiles($name) # $ Alert
$reader = New-Object System.IO.StreamReader($name) # $ Alert
$writer = New-Object -TypeName System.IO.StreamWriter -ArgumentList $name # $ Alert
$stream = [System.IO.FileStream]::new($name, [System.IO.FileMode]::Open) # $ Alert
$info = New-Object System.IO.FileInfo $name # $ Alert

# Remote sources from System.Net.WebClient
$client = New-Object System.Net.WebClient
$remotePath = $client.DownloadString("https://example.com/path") # $ Source
Get-Content -Path $remotePath.Trim() # $ Alert

# Sanitized: only the file name is used
$fileName = [System.IO.Path]::GetFileName($name)
Get-Content (Join-Path "C:\uploads" $fileName) # GOOD
$leaf = Split-Path -Path $name -Leaf
Get-Content (Join-Path "C:\uploads" $leaf) # GOOD

# Sanitized: the path is checked for `..`
if ($name -notmatch '\.\.') {
    Get-Content (Join-Path "C:\uploads" $name) # GOOD
}
if (-not $name.Contains('..')) {
    Get-Content (Join-Path "C:\uploads" $name) # GOOD
}

# Sanitized: the normalized path is checked against the base directory
$root = "C:\uploads\"
$candidate = [System.IO.Path]::GetFullPath((Join-Path $root $name))
if ($candidate.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
    Get-Content $candidate # GOOD
}

function Read-UploadedFile {
    $target = [System.IO.Path]::GetFullPath((Join-Path "C:\uploads\" $name))
    if (-not $target.StartsWith("C:\uploads\")) {
        throw "Invalid path"
    }
    Get-Content $target # GOOD
}

# Not sinks
Test-Path $name # GOOD
Write-Output $name # GOOD

# Constant paths
Get-Content -Path "C:\safe\file.txt" # GOOD
Set-Content -Path "C:\safe\file.txt" -Value $name # GOOD: only the content is remote
