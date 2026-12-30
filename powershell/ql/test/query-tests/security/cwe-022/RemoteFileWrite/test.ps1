$request = Invoke-RestMethod -Uri "https://example.com/api/upload" # $ Source
$name = $request.fileName
$body = $request.content

# Remote path and remote content
Set-Content -Path $name -Value $body # $ Alert
Add-Content $name $body # $ Alert
$body | Out-File -FilePath $name # $ Alert
$body | Set-Content -LiteralPath $name # $ Alert
Export-Csv -InputObject $body -Path $name # $ Alert
New-Item -ItemType File -Path $name -Value $body # $ Alert
[System.IO.File]::WriteAllText($name, $body) # $ Alert
[IO.File]::AppendAllText($name, $body) # $ Alert
[System.IO.File]::WriteAllBytes((Join-Path "C:\uploads" $name), $body) # $ Alert
$writer = New-Object System.IO.StreamWriter($name) # $ Alert
$writer.WriteLine($body)
$stream = [System.IO.File]::OpenWrite($name) # $ Alert
$stream.Write($body, 0, $body.Length)
$fs = [System.IO.FileStream]::new($name, [System.IO.FileMode]::Create) # $ Alert
$fs.Write($body, 0, $body.Length)

# Remote path, operation without caller-supplied content
Remove-Item -Path $name # $ Alert
rm $name -Recurse # $ Alert
Copy-Item -Path "C:\safe\file.txt" -Destination $name # $ Alert
Move-Item -Path $name -Destination "C:\safe\archive" # $ Alert
New-Item -ItemType Directory -Path $name # $ Alert
Invoke-WebRequest -Uri "https://example.com/file" -OutFile $name # $ Alert
Expand-Archive -Path "C:\safe\archive.zip" -DestinationPath $name # $ Alert
[System.IO.File]::Delete($name) # $ Alert
[System.IO.File]::Move("C:\safe\file.txt", $name) # $ Alert
[System.IO.Directory]::CreateDirectory($name) # $ Alert
[System.IO.Directory]::Delete($name, $true) # $ Alert
$info = New-Object System.IO.FileInfo($name) # $ Alert
$info.Delete()

# Remote path, constant content
Set-Content -Path $name -Value "constant" # GOOD: the content is not controlled
[System.IO.File]::WriteAllText($name, "constant") # GOOD: the content is not controlled
Get-Process | Export-Csv -Path $name # GOOD: the content is not controlled

# Read operations are reported by the path-injection query instead
Get-Content -Path $name # GOOD
[System.IO.File]::ReadAllText($name) # GOOD
$readInfo = New-Object System.IO.FileInfo($name) # GOOD
$readInfo.Length
$fsRead = [System.IO.FileStream]::new($name, [System.IO.FileMode]::Open) # GOOD

# Constant path, remote content
Set-Content -Path "C:\safe\file.txt" -Value $body # GOOD

# The remote value does not control the end of the path
Set-Content -Path (Join-Path $name "report.txt") -Value $body # GOOD
Set-Content -Path ([System.IO.Path]::Combine($name, "report.txt")) -Value $body # GOOD
Set-Content -Path ($name + ".txt") -Value $body # GOOD
Set-Content -Path "C:\uploads\$name.txt" -Value $body # GOOD
Set-Content -Path ("C:\uploads\{0}.txt" -f $name) -Value $body # GOOD
Set-Content -Path "C:\uploads\$name" -Value $body # $ Alert
Set-Content -Path ("C:\uploads\" + $name) -Value $body # $ Alert

# Sanitized
$fileName = [System.IO.Path]::GetFileName($name)
Set-Content -Path (Join-Path "C:\uploads" $fileName) -Value $body # GOOD
$root = "C:\uploads\"
$target = [System.IO.Path]::GetFullPath((Join-Path $root $name))
if ($target.StartsWith($root)) {
    Set-Content -Path $target -Value $body # GOOD
}

$items = Invoke-RestMethod -Uri "https://example.com/api/items" # $ Source
foreach ($item in $items.files) {
    Set-Content -Path $item.name -Value $item.content # $ Alert
}
