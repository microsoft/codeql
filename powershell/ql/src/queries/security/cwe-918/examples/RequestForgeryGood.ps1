using namespace System.Net

param($Request, $TriggerMetadata)

$region = $Request.Query.region
if ($region -in @('eu', 'us', 'asia')) {
    # GOOD: the host is fixed and the user input is checked against an allow-list
    $response = Invoke-WebRequest -Uri "https://api.contoso.com/$region/status" -UseBasicParsing
}
