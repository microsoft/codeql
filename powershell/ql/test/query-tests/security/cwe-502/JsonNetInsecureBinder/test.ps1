using namespace Newtonsoft.Json
using namespace Newtonsoft.Json.Serialization

# A binder that returns whatever type the JSON payload asks for.
class PassThroughBinder : Newtonsoft.Json.Serialization.ISerializationBinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        return [Type]::GetType("$typeName, $assemblyName")
    }

    [void] BindToName([Type] $serializedType, [ref] $assemblyName, [ref] $typeName) {
        $assemblyName.Value = $serializedType.Assembly.FullName
        $typeName.Value = $serializedType.FullName
    }
}

# A legacy binder that only logs the type name before returning it.
class LoggingBinder : System.Runtime.Serialization.SerializationBinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        Write-Verbose "Binding $typeName"
        $fullName = $typeName + ", " + $assemblyName
        return [Type]::GetType($fullName)
    }
}

# A binder that derives from DefaultSerializationBinder without adding validation.
class DerivedBinder : DefaultSerializationBinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        $resolved = [Type]::GetType($typeName)
        return $resolved
    }
}

# A binder that delegates to another binder, which may validate the type.
class DelegatingBinder : ISerializationBinder {
    [ISerializationBinder] $Inner

    DelegatingBinder([ISerializationBinder] $inner) {
        $this.Inner = $inner
    }

    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        return $this.Inner.BindToType($assemblyName, $typeName)
    }
}

# A binder that checks the type name against an allow list.
class AllowListBinder : ISerializationBinder {
    [string[]] $Allowed = @('MyApp.Dto')

    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        if ($this.Allowed -contains $typeName) {
            return [Type]::GetType("$typeName, $assemblyName")
        }
        throw "Type $typeName is not allowed"
    }

    [void] BindToName([Type] $serializedType, [ref] $assemblyName, [ref] $typeName) {
        $assemblyName.Value = $null
        $typeName.Value = $serializedType.Name
    }
}

# A binder that returns $null for unexpected types.
class NullBinder : ISerializationBinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        if ($typeName -eq 'MyApp.Dto') {
            return [MyApp.Dto]
        }
        return $null
    }
}

# A binder that always returns a fixed type.
class FixedBinder : ISerializationBinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        return [MyApp.Dto]
    }
}

# A class that is not a binder.
class NotABinder {
    [Type] BindToType([string] $assemblyName, [string] $typeName) {
        return [Type]::GetType($typeName)
    }
}

# BAD: DefaultSerializationBinder resolves any type
$s1 = New-Object Newtonsoft.Json.JsonSerializerSettings
$s1.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::All
$s1.SerializationBinder = New-Object Newtonsoft.Json.Serialization.DefaultSerializationBinder # $ Alert[powershell/microsoft/public/unsafe-type-name-handling-insecure-binder]

# BAD: short name for DefaultSerializationBinder in a hashtable cast
$s2 = [JsonSerializerSettings]@{
    TypeNameHandling    = 'Auto'
    SerializationBinder = [DefaultSerializationBinder]::new() # $ Alert[powershell/microsoft/public/unsafe-type-name-handling-insecure-binder]
}

# BAD: pass-through ISerializationBinder
$s3 = [Newtonsoft.Json.JsonSerializerSettings]::new()
$s3.TypeNameHandling = 'Objects'
$s3.SerializationBinder = [PassThroughBinder]::new() # $ Alert[powershell/microsoft/public/unsafe-type-name-handling-insecure-binder]

# BAD: pass-through legacy SerializationBinder via the Binder property
$b4 = [LoggingBinder]::new()
$s4 = New-Object Newtonsoft.Json.JsonSerializer
$s4.TypeNameHandling = 'All'
$s4.Binder = $b4 # $ Alert[powershell/microsoft/public/unsafe-type-name-handling-insecure-binder]

# BAD: derived DefaultSerializationBinder that defers to the base implementation
$s5 = New-Object Newtonsoft.Json.JsonSerializerSettings -Property @{ TypeNameHandling = 'All'; SerializationBinder = (New-Object DerivedBinder) } # $ Alert[powershell/microsoft/public/unsafe-type-name-handling-insecure-binder]

# GOOD: allow-list binder that throws for unexpected types
$g1 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g1.TypeNameHandling = 'All'
$g1.SerializationBinder = [AllowListBinder]::new() # GOOD

# GOOD: binder that returns $null for unexpected types
$g2 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g2.TypeNameHandling = 'All'
$g2.SerializationBinder = [NullBinder]::new() # GOOD

# GOOD: binder that never uses the requested type name
$g3 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g3.TypeNameHandling = 'All'
$g3.SerializationBinder = [FixedBinder]::new() # GOOD

# GOOD: TypeNameHandling is None, so the binder is not consulted
$g4 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g4.TypeNameHandling = 'None'
$g4.SerializationBinder = [PassThroughBinder]::new() # GOOD

# GOOD: TypeNameHandling is not set
$g5 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g5.SerializationBinder = New-Object Newtonsoft.Json.Serialization.DefaultSerializationBinder # GOOD

# GOOD: the binder delegates to another binder
$g7 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g7.TypeNameHandling = 'All'
$g7.SerializationBinder = [DelegatingBinder]::new([AllowListBinder]::new()) # GOOD

# GOOD: the class is not a serialization binder
$g6 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g6.TypeNameHandling = 'All'
$g6.SerializationBinder = [NotABinder]::new() # GOOD
