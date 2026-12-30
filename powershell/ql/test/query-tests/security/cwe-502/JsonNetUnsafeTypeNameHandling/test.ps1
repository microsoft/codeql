using namespace Newtonsoft.Json

# BAD: enum member, fully qualified
$s1 = New-Object Newtonsoft.Json.JsonSerializerSettings
$s1.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::Auto # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]
$o1 = [Newtonsoft.Json.JsonConvert]::DeserializeObject($json, $s1)

# BAD: string value, constructor call
$s2 = [Newtonsoft.Json.JsonSerializerSettings]::new()
$s2.TypeNameHandling = 'All' # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: short type names via `using namespace`
$s3 = [JsonSerializerSettings]::new()
$s3.TypeNameHandling = [TypeNameHandling]::Objects # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: integer value
$s4 = New-Object -TypeName Newtonsoft.Json.JsonSerializerSettings
$s4.TypeNameHandling = 4 # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: double-quoted string with flags
$s5 = New-Object Newtonsoft.Json.JsonSerializerSettings
$s5.TypeNameHandling = "Objects, Arrays" # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: hashtable cast
$s6 = [Newtonsoft.Json.JsonSerializerSettings]@{ TypeNameHandling = 'All' } # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: hashtable cast spread over multiple lines
$s7 = [JsonSerializerSettings]@{
    MaxDepth         = 32
    TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::Auto # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]
}

# BAD: New-Object -Property
$s8 = New-Object Newtonsoft.Json.JsonSerializerSettings -Property @{ TypeNameHandling = 'Arrays' } # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: JsonSerializer created with New-Object
$ser1 = New-Object Newtonsoft.Json.JsonSerializer
$ser1.TypeNameHandling = 'Auto' # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]
$o2 = $ser1.Deserialize($reader)

# BAD: JsonSerializer created with a static factory
$ser2 = [Newtonsoft.Json.JsonSerializer]::Create()
$ser2.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::All # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: the unsafe value is stored in a variable first
$tnh = [Newtonsoft.Json.TypeNameHandling]::All
$s9 = New-Object Newtonsoft.Json.JsonSerializerSettings
$s9.TypeNameHandling = $tnh # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: cast of a string to the enum type
$s10 = New-Object Newtonsoft.Json.JsonSerializerSettings
$s10.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]'Objects' # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]

# BAD: assigning $null to the binder does not restrict types
$s11 = New-Object Newtonsoft.Json.JsonSerializerSettings
$s11.TypeNameHandling = 'All' # $ Alert[powershell/microsoft/public/unsafe-type-name-handling]
$s11.SerializationBinder = $null

# GOOD: TypeNameHandling.None
$g1 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g1.TypeNameHandling = [Newtonsoft.Json.TypeNameHandling]::None # GOOD

# GOOD: integer 0 (None)
$g2 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g2.TypeNameHandling = 0 # GOOD

# GOOD: string 'None'
$g3 = [Newtonsoft.Json.JsonSerializerSettings]@{ TypeNameHandling = 'None' } # GOOD

# GOOD: a SerializationBinder restricts the types that can be deserialized
$g4 = New-Object Newtonsoft.Json.JsonSerializerSettings
$g4.TypeNameHandling = 'All' # GOOD
$g4.SerializationBinder = [AllowListBinder]::new()

# GOOD: the legacy Binder property is set
$g5 = New-Object Newtonsoft.Json.JsonSerializer
$g5.TypeNameHandling = 'Auto' # GOOD
$g5.Binder = $binder

# GOOD: binder set in the hashtable cast
$g6 = [Newtonsoft.Json.JsonSerializerSettings]@{ TypeNameHandling = 'All'; SerializationBinder = $binder } # GOOD

# GOOD: binder set in -Property
$g7 = New-Object Newtonsoft.Json.JsonSerializerSettings -Property @{ TypeNameHandling = 'All'; SerializationBinder = $binder } # GOOD

# GOOD: binder set by assignment after a hashtable cast
$g8 = [Newtonsoft.Json.JsonSerializerSettings]@{ TypeNameHandling = 'All' } # GOOD
$g8.SerializationBinder = $binder

# GOOD: unrelated type with a TypeNameHandling property
$g9 = New-Object Some.Other.Settings
$g9.TypeNameHandling = 'All' # GOOD

# GOOD: fresh settings passed directly to SerializeObject are only used for serialization
$out = [Newtonsoft.Json.JsonConvert]::SerializeObject($obj, [Newtonsoft.Json.JsonSerializerSettings]@{ TypeNameHandling = 'All' }) # GOOD
