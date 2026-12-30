$json = Read-Host "Enter a JSON document"
# BAD: duplicate properties are silently merged (the last value wins)
$doc = [Newtonsoft.Json.Linq.JObject]::Parse($json)
