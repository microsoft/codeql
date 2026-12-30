# Download a configuration bundle and store each file it contains
$bundle = Invoke-RestMethod -Uri "https://config.example.com/bundle"

foreach ($file in $bundle.files) {
    # BAD: both the path and the content of the file are controlled by the server
    Set-Content -Path (Join-Path "C:\ProgramData\MyApp" $file.name) -Value $file.content
}
