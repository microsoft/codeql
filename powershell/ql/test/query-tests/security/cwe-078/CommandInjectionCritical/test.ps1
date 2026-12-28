function Invoke-InputText {
    [CmdletBinding()]
    param([string] $Text)

    Invoke-Expression -Command $Text # $ Alert
}

function Invoke-ConstantText {
    [CmdletBinding()]
    param($Text)

    Invoke-Expression $Text # No alert: the only caller supplies a constant.
}

function Invoke-IntegerValue {
    param([int] $Value)

    Invoke-Expression "Write-Output $Value" # No alert: integer binding restricts the text.
}

$inputText = Read-Host 'Enter text'
Invoke-InputText -Text $inputText
Invoke-ConstantText -Text 'Get-Date'
Invoke-IntegerValue -Value $inputText

[System.Management.Automation.ScriptBlock]::Create("Write-Output $inputText") # $ Alert
iex ('Write-Output ' + $inputText) # $ Alert
$inputText | Invoke-Expression # $ Alert

Invoke-Expression -Command 'Get-Date' -ErrorVariable $inputText # No alert: not command text.
$scriptBlock = { param($Value) Write-Output $Value }
& $scriptBlock $inputText # No alert: input is passed as data.
& $inputText # No alert: command or script path, not PowerShell text.
. $inputText # No alert: script path, not PowerShell text.
