param([string] $Json)

class PassThroughBinder : Newtonsoft.Json.Serialization.ISerializationBinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        # BAD: returns whatever type the payload asks for
        return [Type]::GetType("$typeName, $assemblyName")
    }

    [void] BindToName([Type] $serializedType, [ref] $assemblyName, [ref] $typeName) {
        $assemblyName.Value = $serializedType.Assembly.FullName
        $typeName.Value = $serializedType.FullName
    }
}

$settings = New-Object Newtonsoft.Json.JsonSerializerSettings
$settings.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::Auto
$settings.SerializationBinder = [PassThroughBinder]::new()
$obj = [Newtonsoft.Json.JsonConvert]::DeserializeObject($Json, $settings)
