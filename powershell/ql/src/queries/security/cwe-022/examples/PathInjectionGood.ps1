# An HTTP-triggered Azure Function that returns the content of a requested report
param($Request, $TriggerMetadata)

$root = [System.IO.Path]::GetFullPath("C:\home\reports\")
# GOOD: only the file name component of the user input is used
$fileName = [System.IO.Path]::GetFileName($Request.Query.file)
$path = [System.IO.Path]::GetFullPath((Join-Path $root $fileName))

# GOOD: the normalized path is checked to be inside the reports directory
if (-not $path.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Invalid file name"
}
$content = Get-Content -Path $path -Raw

Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
    StatusCode = [System.Net.HttpStatusCode]::OK
    Body = $content
})
