# PowerShell 7. Offline preflight for the app, extension, data and optional unsigned IPA.
param([string]$Ipa)
$ErrorActionPreference = 'Stop'
if ($Ipa) { $Ipa = (Resolve-Path -LiteralPath $Ipa).Path }
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    & "$PSScriptRoot/核验Alpha.ps1"
    $island = 'iOS/CourseIsland'
    $app = 'iOS/GoldenAge'
    & swiftc -frontend -parse -target arm64-apple-ios17.0 "$app/CourseAttributes.swift" "$island/CourseWidget.swift"
    if ($LASTEXITCODE) { throw 'CourseIsland syntax error' }
    [xml]$appInfo = Get-Content -Raw -LiteralPath "$app/Info.plist"
    [xml]$widgetInfo = Get-Content -Raw -LiteralPath "$island/Info.plist"
    if (!$appInfo.SelectSingleNode("//key[.='NSSupportsLiveActivities']/following-sibling::*[1][self::true]") -or
        !$widgetInfo.SelectSingleNode("//string[.='com.apple.widgetkit-extension']")) { throw 'Check extension settings' }
    $regions = Get-Content -Raw -LiteralPath "$app/Regions.json" | ConvertFrom-Json
    if ($regions.Count -ne 34 -or $regions.cities.Count -lt 340 -or $regions.cities.districts.Count -lt 3000) { throw 'Incomplete data' }
    $default = (($regions | Where-Object name -eq '浙江省').cities | Where-Object name -eq '金华市').districts
    if ('婺城区' -notin $default) { throw 'Missing default district' }
    foreach ($province in $regions) {
        if (!$province.cities.Count -or ($province.cities.name | Sort-Object -Unique).Count -ne $province.cities.Count) { throw $province.name }
        foreach ($city in $province.cities) {
            if (!$city.districts.Count -or ($city.districts | Sort-Object -Unique).Count -ne $city.districts.Count) { throw $city.name }
        }
    }
    "OK regions $($regions.Count) / $($regions.cities.Count) / $($regions.cities.districts.Count)"
    if ($Ipa) {
        $zip = [IO.Compression.ZipFile]::OpenRead($Ipa)
        try {
            foreach ($item in 'Info.plist','GoldenAge','PlugIns/CourseIsland.appex/Info.plist','PlugIns/CourseIsland.appex/CourseIsland','Regions.json','Regions-LICENSE.txt','PrivacyInfo.xcprivacy','Assets.car') {
                if (!$zip.GetEntry("Payload/GoldenAge.app/$item").Length) { throw "Missing $item" }
            }
            $stream = $zip.GetEntry("Payload/GoldenAge.app/Regions.json").Open()
            try { $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)) }
            finally { $stream.Dispose() }
            if ($digest -ne (Get-FileHash -LiteralPath "$app/Regions.json").Hash) { throw 'Region data mismatch' }
            "OK IPA with course extension. SHA-256 $((Get-FileHash -LiteralPath $Ipa).Hash)"
        } finally { $zip.Dispose() }
    }
} finally { Pop-Location }
