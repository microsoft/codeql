param([string] $Json)

class AllowListBinder : Newtonsoft.Json.Serialization.ISerializationBinder {
    [hashtable] $Allowed = @{ 'Contoso.Order' = [Contoso.Order]; 'Contoso.Invoice' = [Contoso.Invoice] }

    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        # GOOD: only types on the allow list can be deserialized
        if ($this.Allowed.ContainsKey($typeName)) {
            return $this.Allowed[$typeName]
        }
        throw "Unexpected type '$typeName'"
    }

    [void] BindToName([Type] $serializedType, [ref] $assemblyName, [ref] $typeName) {
        $assemblyName.Value = $null
        $typeName.Value = $serializedType.FullName
    }
}

$settings = New-Object Newtonsoft.Json.JsonSerializerSettings
$settings.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::Auto
$settings.SerializationBinder = [AllowListBinder]::new()
$obj = [Newtonsoft.Json.JsonConvert]::DeserializeObject($Json, $settings)
