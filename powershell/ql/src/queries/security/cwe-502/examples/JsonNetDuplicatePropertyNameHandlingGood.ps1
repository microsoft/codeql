$json = Read-Host "Enter a JSON document"
# GOOD: a document with duplicate properties is rejected
$loadSettings = New-Object Newtonsoft.Json.Linq.JsonLoadSettings
$loadSettings.DuplicatePropertyNameHandling = [Newtonsoft.Json.Linq.DuplicatePropertyNameHandling]::Error
$doc = [Newtonsoft.Json.Linq.JObject]::Parse($json, $loadSettings)
