# Download a configuration bundle and store each file it contains
$bundle = Invoke-RestMethod -Uri "https://config.example.com/bundle"
$root = [System.IO.Path]::GetFullPath("C:\ProgramData\MyApp\")

foreach ($file in $bundle.files) {
    # GOOD: the file name is reduced to its last component and the normalized
    # path is checked to be inside the application directory
    $fileName = [System.IO.Path]::GetFileName($file.name)
    $path = [System.IO.Path]::GetFullPath((Join-Path $root $fileName))
    if (-not $path.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Invalid file name: $($file.name)"
    }
    Set-Content -Path $path -Value $file.content
}
