using namespace Newtonsoft.Json.Linq

# BAD: JObject.Parse without load settings uses DuplicatePropertyNameHandling.Replace
$json1 = Read-Host "Enter JSON" # $ Source[powershell/microsoft/public/unsafe-duplicate-property-name-handling]
$o1 = [Newtonsoft.Json.Linq.JObject]::Parse($json1) # $ Alert[powershell/microsoft/public/unsafe-duplicate-property-name-handling]

# BAD: short type name, JToken.Parse
$json2 = Read-Host "Enter JSON" # $ Source[powershell/microsoft/public/unsafe-duplicate-property-name-handling]
$o2 = [JToken]::Parse($json2) # $ Alert[powershell/microsoft/public/unsafe-duplicate-property-name-handling]

# BAD: settings that do not set DuplicatePropertyNameHandling
$json3 = Read-Host "Enter JSON" # $ Source[powershell/microsoft/public/unsafe-duplicate-property-name-handling]
$ls3 = New-Object Newtonsoft.Json.Linq.JsonLoadSettings
$ls3.CommentHandling = [Newtonsoft.Json.Linq.CommentHandling]::Ignore
$o3 = [Newtonsoft.Json.Linq.JObject]::Parse($json3, $ls3) # $ Alert[powershell/microsoft/public/unsafe-duplicate-property-name-handling]

# BAD: DuplicatePropertyNameHandling.Ignore
$json4 = Read-Host "Enter JSON" # $ Source[powershell/microsoft/public/unsafe-duplicate-property-name-handling]
$ls4 = [Newtonsoft.Json.Linq.JsonLoadSettings]::new()
$ls4.DuplicatePropertyNameHandling = [Newtonsoft.Json.Linq.DuplicatePropertyNameHandling]::Ignore
$o4 = [Newtonsoft.Json.Linq.JArray]::Parse($json4, $ls4) # $ Alert[powershell/microsoft/public/unsafe-duplicate-property-name-handling]

# BAD: DuplicatePropertyNameHandling.Replace in a hashtable cast
$json5 = Read-Host "Enter JSON" # $ Source[powershell/microsoft/public/unsafe-duplicate-property-name-handling]
$ls5 = [JsonLoadSettings]@{ DuplicatePropertyNameHandling = 'Replace' }
$o5 = [JObject]::Parse($json5, $ls5) # $ Alert[powershell/microsoft/public/unsafe-duplicate-property-name-handling]

# BAD: JToken.Load from a reader over user input
$json6 = Read-Host "Enter JSON" # $ Source[powershell/microsoft/public/unsafe-duplicate-property-name-handling]
$reader6 = [Newtonsoft.Json.JsonTextReader]::new([System.IO.StringReader]::new($json6))
$o6 = [Newtonsoft.Json.Linq.JToken]::Load($reader6) # $ Alert[powershell/microsoft/public/unsafe-duplicate-property-name-handling]

# GOOD: DuplicatePropertyNameHandling.Error
$json7 = Read-Host "Enter JSON"
$ls7 = New-Object Newtonsoft.Json.Linq.JsonLoadSettings
$ls7.DuplicatePropertyNameHandling = [Newtonsoft.Json.Linq.DuplicatePropertyNameHandling]::Error
$o7 = [Newtonsoft.Json.Linq.JObject]::Parse($json7, $ls7) # GOOD

# GOOD: 'Error' in a hashtable cast
$json8 = Read-Host "Enter JSON"
$o8 = [JObject]::Parse($json8, [JsonLoadSettings]@{ DuplicatePropertyNameHandling = 'Error' }) # GOOD

# GOOD: 'Error' via New-Object -Property
$json9 = Read-Host "Enter JSON"
$ls9 = New-Object Newtonsoft.Json.Linq.JsonLoadSettings -Property @{ DuplicatePropertyNameHandling = 2 }
$o9 = [JObject]::Parse($json9, $ls9) # GOOD

# GOOD: constant JSON is not attacker-controlled
$o10 = [Newtonsoft.Json.Linq.JObject]::Parse('{"a": 1}') # GOOD

# GOOD: an unrelated Parse method
$json11 = Read-Host "Enter a number"
$n11 = [int]::Parse($json11) # GOOD
