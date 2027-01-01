[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $ReleaseTag,

    [Parameter(Mandatory = $true)]
    [string] $WindowsExe,

    [Parameter(Mandatory = $true)]
    [string] $WindowsSource,

    [Parameter(Mandatory = $true)]
    [string] $AndroidApk,

    [Parameter(Mandatory = $true)]
    [string] $RcName,

    [Parameter(Mandatory = $true)]
    [string] $AndroidVersion
)

$ErrorActionPreference = 'Stop'
$repo = 'ChrisG333/GargoylesGear-Downloads'
$api = "https://api.github.com/repos/$repo"

foreach ($file in @($WindowsExe, $WindowsSource, $AndroidApk)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Missing required Trial file: $file"
    }
}

$credentials = & git credential fill
$password = ($credentials | Where-Object { $_ -like 'password=*' } |
    Select-Object -First 1) -replace '^password='
if ([string]::IsNullOrWhiteSpace($password)) {
    throw 'GitHub credentials are unavailable. Run gh auth or configure git credential access.'
}

$headers = @{
    Authorization = "Bearer $password"
    Accept = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
}

$windowsHash = (Get-FileHash -LiteralPath $WindowsExe -Algorithm SHA256).Hash
$androidHash = (Get-FileHash -LiteralPath $AndroidApk -Algorithm SHA256).Hash
$release = Invoke-RestMethod -Uri "$api/releases/tags/$ReleaseTag" -Headers $headers

$obsolete = @(
    'Gargoyle-POTA-APP-RC4-Trial.exe',
    'Gargoyle-POTA-APP-RC5-Trial.exe',
    'Gargoyle-POTA-APP-RC9-Trial.exe'
) + @($release.assets.name | Where-Object {
    $_ -match '^Gargoyle-POTA-APP-RC\d+-Trial\.exe$' -or
    $_ -match '^Gargoyle-POTA-APP-RC\d+-Trial-Source\.zip$'
})
$obsolete = @($obsolete | Sort-Object -Unique)

foreach ($name in $obsolete) {
    foreach ($asset in @($release.assets | Where-Object { $_.name -eq $name })) {
        Invoke-RestMethod -Method Delete `
            -Uri "$api/releases/assets/$($asset.id)" -Headers $headers
    }
}

$release = Invoke-RestMethod -Uri "$api/releases/tags/$ReleaseTag" -Headers $headers
$windowsName = 'Gargoyle-POTA-App-Windows-Trial.exe'
$windowsSourceName = 'Gargoyle-POTA-App-Windows-Trial-Source.zip'
$androidName = 'Gargoyle-POTA-App-Android-Trial.apk'
$rcWindowsName = "Gargoyle-POTA-APP-$RcName-Trial.exe"
$rcWindowsSourceName = "Gargoyle-POTA-APP-$RcName-Trial-Source.zip"

$uploads = @(
    @{ Name = $windowsName; Path = $WindowsExe; ContentType = 'application/octet-stream' },
    @{ Name = $windowsSourceName; Path = $WindowsSource; ContentType = 'application/zip' },
    @{ Name = $rcWindowsName; Path = $WindowsExe; ContentType = 'application/octet-stream' },
    @{ Name = $rcWindowsSourceName; Path = $WindowsSource; ContentType = 'application/zip' },
    @{ Name = 'app-trial.apk'; Path = $AndroidApk; ContentType = 'application/vnd.android.package-archive' },
    @{ Name = $androidName; Path = $AndroidApk; ContentType = 'application/vnd.android.package-archive' }
)

foreach ($upload in $uploads) {
    foreach ($existing in @($release.assets | Where-Object { $_.name -eq $upload.Name })) {
        Invoke-RestMethod -Method Delete `
            -Uri "$api/releases/assets/$($existing.id)" -Headers $headers
    }

    $uploadUri = "https://uploads.github.com/repos/$repo/releases/$($release.id)/assets" +
        "?name=$([uri]::EscapeDataString($upload.Name))"
    Invoke-RestMethod -Method Post -Uri $uploadUri -Headers $headers `
        -ContentType $upload.ContentType -InFile $upload.Path
}

$body = @"
Gargoyle POTA App - 30-day Trials

The Trial starts when first opened. After 30 days, app-controlled transmitting is disabled; receiving and logging remain available.

## Windows: $RcName Trial

* [Download the Windows x64 installer](https://github.com/$repo/releases/latest/download/$windowsName)
* [Windows corresponding source code](https://github.com/$repo/releases/latest/download/$windowsSourceName)
* SHA-256: `$windowsHash`
* Windows 10 version 2004 or later and the x64 .NET 10 Desktop Runtime are required. The installer offers to download the runtime if it is missing.
* The Windows installer is unsigned and may trigger a security warning.

## Android: $AndroidVersion-trial

* [Download the Android APK](https://github.com/$repo/releases/latest/download/$androidName)
* SHA-256: `$androidHash`
* Android 8.0 or later is required. Installing an APK downloaded outside Google Play may require permission to install unknown apps.
* Android Trial and the existing Android app have separate settings and logs. If you installed an earlier development-signed Trial, export its data and uninstall it before installing this version.
* Open-source licence notices are available in the app's Settings.

## Radio safety

Test a new radio connection with a suitable dummy load before transmitting on air. Stay at the radio and be prepared to stop transmission using its physical controls. Radio and device compatibility varies.

GitHub automatically generates archives named "Source code" for this downloads repository. Those archives contain the repository's download information, not the application source. Use the Windows source link above.
"@

$patch = @{ body = $body } | ConvertTo-Json -Compress
Invoke-RestMethod -Method Patch -Uri "$api/releases/$($release.id)" `
    -Headers $headers -ContentType 'application/json' -Body $patch

$readme = @"
# GargoylesGear Downloads

Download the Gargoyle POTA App 30-day Trials for Windows and Android.

The Trial starts when first opened. After 30 days, app-controlled
transmitting is disabled; receiving and logging remain available.

## Windows: $RcName Trial

- [Download the Windows x64 installer](https://github.com/$repo/releases/latest/download/$windowsName)
- [Windows corresponding source code](https://github.com/$repo/releases/latest/download/$windowsSourceName)
- SHA-256: `$windowsHash`
- Windows 10 version 2004 or later and the x64 .NET 10 Desktop Runtime are
  required. The installer offers to download the runtime if it is missing.
- The Windows installer is unsigned and may trigger a security warning.

## Android: $AndroidVersion-trial

- [Download the Android APK](https://github.com/$repo/releases/latest/download/$androidName)
- SHA-256: `$androidHash`
- Android 8.0 or later is required. Installing an APK downloaded outside
  Google Play may require permission to install unknown apps.
- Android Trial and the existing Android app have separate settings and logs.
  If you installed an earlier development-signed Trial, export its data and
  uninstall it before installing this version.
- Open-source licence notices are available in the app's Settings.

## Radio safety

Test a new radio connection with a suitable dummy load before transmitting
on air. Stay at the radio and be prepared to stop transmission using its
physical controls. Radio and device compatibility varies.

See the [Trial release](https://github.com/$repo/releases/tag/$ReleaseTag)
for release details. GitHub automatically generates archives named
"Source code" for this downloads repository. Those archives contain the
repository's download information, not the application source. Use the
Windows source link above.
"@
Set-Content -LiteralPath (Join-Path $PSScriptRoot 'README.md') -Value $readme -Encoding UTF8

$urls = @(
    "https://github.com/$repo/releases/latest/download/$windowsName",
    "https://github.com/$repo/releases/latest/download/$windowsSourceName",
    "https://github.com/$repo/releases/latest/download/$androidName"
)

foreach ($url in $urls) {
    $response = Invoke-WebRequest -Uri $url -Method Head -MaximumRedirection 10
    if ($response.StatusCode -ne 200) {
        throw "Download verification failed: $url returned HTTP $($response.StatusCode)"
    }
}

Write-Host 'Updated Trial release and verified Windows, source and Android downloads.'
