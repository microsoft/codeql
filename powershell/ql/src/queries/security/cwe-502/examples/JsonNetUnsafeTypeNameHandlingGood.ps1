param([string] $Json)

# GOOD: TypeNameHandling is None (the default), so type names in the payload are ignored
$settings = New-Object Newtonsoft.Json.JsonSerializerSettings
$settings.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::None
$obj = [Newtonsoft.Json.JsonConvert]::DeserializeObject($Json, $settings)
