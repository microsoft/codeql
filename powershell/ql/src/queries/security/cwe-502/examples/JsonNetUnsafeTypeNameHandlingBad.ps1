param([string] $Json)

$settings = New-Object Newtonsoft.Json.JsonSerializerSettings
# BAD: the JSON payload can name any .NET type to instantiate
$settings.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::All
$obj = [Newtonsoft.Json.JsonConvert]::DeserializeObject($Json, $settings)
