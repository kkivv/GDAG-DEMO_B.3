# Run with PowerShell 7. Read-only checks, no credentials and no network requests.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $root
try {
    $project = 'iOS/GoldenAge.xcodeproj'
    $pbx = Get-Content -LiteralPath "$project/project.pbxproj" -Raw -Encoding UTF8
    $defs = [regex]::Matches($pbx,'(?m)^\s*([0-9A-F]{24}) = \{ isa = ') | ForEach-Object { $_.Groups[1].Value }
    $refs = [regex]::Matches($pbx,'\b[0-9A-F]{24}\b') | ForEach-Object Value | Sort-Object -Unique
    if (($defs.Count -ne $refs.Count) -or (Compare-Object $defs $refs)) { throw 'Missing or duplicate Xcode object' }
    [xml]$scheme = Get-Content -LiteralPath "$project/xcshareddata/xcschemes/GoldenAge.xcscheme" -Raw -Encoding UTF8
    foreach ($r in $scheme.SelectNodes('//BuildableReference')) {
        if ($r.BlueprintIdentifier -notin $defs) { throw 'Missing scheme target' }
    }
    [xml]$privacy = Get-Content -LiteralPath 'iOS/GoldenAge/PrivacyInfo.xcprivacy' -Raw -Encoding UTF8
    $assets = Get-ChildItem -LiteralPath iOS/GoldenAge/Assets.xcassets -Recurse -Filter Contents.json
    foreach ($file in $assets) {
        $meta = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
        foreach ($image in $meta.images) {
            $bytes = [IO.File]::ReadAllBytes((Join-Path $file.DirectoryName $image.filename))
            if ($bytes[0] -ne 137 -or $bytes[1] -ne 80 -or $bytes[25] -ne 2 -or [BitConverter]::ToString($bytes,16,8) -ne '00-00-04-00-00-00-04-00') { throw "Invalid asset $file" }
        }
    }
    $files = Get-ChildItem iOS/GoldenAge/*.swift,iOS/GoldenAgeUITests/*.swift
    foreach ($file in $files) {
        if (!$pbx.Contains("path = $($file.Name);")) { throw "Unregistered Swift file $file" }
    }
    $swift = Get-Command swiftc.exe -ErrorAction SilentlyContinue
    if (!$swift) { throw 'Run in a new PowerShell window after installing Swift' }
    $paths = @($files.FullName)
    & $swift.Source -frontend -parse -target arm64-apple-ios17.0 $paths
    if ($LASTEXITCODE) { throw 'Swift parse failed' }
    "OK Xcode object references $($refs.Count), source files $($files.Count), asset catalogs $($assets.Count)"
    $android = 'fageiwodeyuanma/goldenage-pro-3.6.2'
    if (Test-Path -LiteralPath $android) {
        $src = Get-ChildItem "$android/core/src","$android/app/src/main/java" -Recurse -Filter '*.java' | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }
        $java = $src -join "\n"
        $swiftRoot = 'Packages/JinnianCore/Sources/JinnianCore'
        $api = (Get-Content -LiteralPath "$swiftRoot/SchoolAPI.swift","$swiftRoot/StudentService.swift" -Raw -Encoding UTF8) -join "\n"
        $routes = [regex]::Matches($api,'(?:case \w+|c\.path) = "(/(?:cloud|dc)/[^"]+)"')
        $missing = @(foreach ($item in $routes) {
            $path = $item.Groups[1].Value -replace '^/cloud',''
            if (!$java.Contains($path)) {
                if ($path -eq '/message/message-custom/byMonth' -and $java.Contains('/message/message-custom') -and $java.Contains('"/byMonth"')) { continue }
                $path
            }
        })
        if ($missing.Count) { throw "Paths not found in Java: $missing" }
        $auth = Get-Content -LiteralPath "$android/app/src/main/assets/auth-protocol.json" -Raw | ConvertFrom-Json
        $rsa = [System.Security.Cryptography.RSA]::Create()
        try {
            $n = 0
            $rsa.ImportSubjectPublicKeyInfo([Convert]::FromBase64String($auth.publicKey),[ref]$n)
            $pk = [Convert]::ToBase64String($rsa.ExportRSAPublicKey())
        } finally { $rsa.Dispose() }
        $session = Get-Content -LiteralPath 'iOS/GoldenAge/Session.swift' -Raw -Encoding UTF8
        if (!$session.Contains($pk)) { throw 'School public key mismatch' }
        $login = Get-Content -LiteralPath 'iOS/GoldenAge/GoldenAgeApp.swift' -Raw -Encoding UTF8
        if ($login -notmatch ('"mobileV"\s*:\s*"' + [regex]::Escape($auth.mobileVersion) + '"')) { throw 'Mobile version mismatch' }
        "OK $($routes.Count) route strings, school public key and protocol version"
    } else { 'Android source absent, skipped Android comparison.' }
    'Syntax and local consistency only. Run the Mac verification script for the actual iOS build.'
} finally { Pop-Location }
