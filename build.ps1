[CmdletBinding()]
param(
    [switch]$Clean,
    [switch]$SkipDownload
)

$ErrorActionPreference = 'Stop'

$root = $PSScriptRoot
$viseVersion = '1.1.0'
$viseZipName = "VISE-Runner-Bundle-$viseVersion-windows-x64.zip"
$viseUrl = "https://github.com/letilav0/VISE/releases/download/v$viseVersion/$viseZipName"
$viseSha256 = '332fa77015bf4265c0bed805743c5cc403760ab1f9b37d01b5d8a366fb8755df'

$cache = Join-Path $root '.cache'
$build = Join-Path $root '.build'
$dist = Join-Path $root 'dist'

if ($Clean) {
    foreach ($dir in @($build, $dist)) {
        if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    }
}

New-Item -ItemType Directory -Force -Path $cache, $build, $dist | Out-Null

# ---------------------------------------------------------------------------
# 1. VISE runtime (not committed to the repository; downloaded and verified)
# ---------------------------------------------------------------------------
$viseDir = Join-Path $cache "vise-$viseVersion"
$bundleRoot = Join-Path $viseDir "VISE-Runner-Bundle-$viseVersion-windows-x64"
$bundleCore = Join-Path $bundleRoot 'vise_core.dll'

if (-not (Test-Path -LiteralPath $bundleCore)) {
    if ($SkipDownload) {
        throw "VISE runtime not found at $bundleRoot and -SkipDownload was set."
    }
    $zipPath = Join-Path $cache $viseZipName
    if (-not (Test-Path -LiteralPath $zipPath)) {
        Write-Host "Downloading VISE $viseVersion..."
        Invoke-WebRequest -Uri $viseUrl -OutFile $zipPath -UseBasicParsing
    }
    $actualSha = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualSha -ne $viseSha256) {
        throw "VISE bundle SHA-256 mismatch: expected $viseSha256, got $actualSha"
    }
    Write-Host "Extracting VISE runtime..."
    Expand-Archive -LiteralPath $zipPath -DestinationPath $viseDir -Force
    if (-not (Test-Path -LiteralPath $bundleCore)) {
        throw "Extracted VISE bundle does not contain vise_core.dll at $bundleRoot"
    }
}

# ---------------------------------------------------------------------------
# 2. Build the native Tequila loader DLL (MSVC x64)
# ---------------------------------------------------------------------------
$vcvars = $null
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (Test-Path -LiteralPath $vswhere) {
    $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null
    if ($vsPath) {
        $candidate = Join-Path $vsPath.Trim() 'VC\Auxiliary\Build\vcvars64.bat'
        if (Test-Path -LiteralPath $candidate) { $vcvars = $candidate }
    }
}
if (-not $vcvars) {
    $candidates = @(
        'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat',
        'C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat',
        'C:\Program Files\Microsoft Visual Studio\2022\Professional\VC\Auxiliary\Build\vcvars64.bat',
        'C:\Program Files\Microsoft Visual Studio\2022\Enterprise\VC\Auxiliary\Build\vcvars64.bat'
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { $vcvars = $candidate; break }
    }
}
if (-not $vcvars) {
    throw 'Visual Studio Build Tools with the MSVC x64 toolchain were not found.'
}

$dllPath = Join-Path $build 'MinimalOutfits.dll'
$objPath = Join-Path $build 'MinimalOutfits.obj'
$srcPath = Join-Path $root 'src\MinimalOutfits.cpp'
$compile = "call `"$vcvars`" >nul && cl /nologo /LD /O2 /MT /W3 /DUNICODE /D_UNICODE `"$srcPath`" /Fo:`"$objPath`" /Fe:`"$dllPath`" /link /SUBSYSTEM:WINDOWS"
Write-Host 'Building MinimalOutfits.dll...'
& cmd.exe /c $compile
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $dllPath)) {
    throw 'MSVC build failed.'
}

# ---------------------------------------------------------------------------
# 3. Assemble the ready-to-install Tequila mod
#    dist\MinimalOutfits.dll + dist\MinimalOutfits\
# ---------------------------------------------------------------------------
$modRoot = Join-Path $dist 'MinimalOutfits'
New-Item -ItemType Directory -Force -Path `
    $modRoot,
    (Join-Path $modRoot 'profiles'),
    (Join-Path $modRoot 'plugins'),
    (Join-Path $modRoot 'scripts\lib') | Out-Null

Copy-Item -LiteralPath $dllPath -Destination (Join-Path $dist 'MinimalOutfits.dll') -Force
Copy-Item -LiteralPath (Join-Path $bundleRoot 'vise_core.dll') -Destination $modRoot -Force
Copy-Item -LiteralPath (Join-Path $bundleRoot 'ViceHook.dll') -Destination $modRoot -Force
Copy-Item -LiteralPath (Join-Path $bundleRoot 'vise-bundle.json') -Destination $modRoot -Force
Copy-Item -LiteralPath (Join-Path $bundleRoot 'profiles\1.0.2.1.json') -Destination (Join-Path $modRoot 'profiles') -Force
Copy-Item -LiteralPath (Join-Path $bundleRoot 'profiles\natives.1.0.2.1.json') -Destination (Join-Path $modRoot 'profiles') -Force
Copy-Item -LiteralPath (Join-Path $bundleRoot 'plugins\vise-luau.asi') -Destination (Join-Path $modRoot 'plugins') -Force
Copy-Item -LiteralPath (Join-Path $root 'runtime\vise.ini') -Destination $modRoot -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts\minimal_outfits.luau') -Destination (Join-Path $modRoot 'scripts') -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts\lib\npc_director.luau') -Destination (Join-Path $modRoot 'scripts\lib') -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts\lib\world_nav.luau') -Destination (Join-Path $modRoot 'scripts\lib') -Force

Write-Host ''
Write-Host 'Build complete:' -ForegroundColor Green
Write-Host "  $(Join-Path $dist 'MinimalOutfits.dll')"
Write-Host "  $modRoot\"
Write-Host ''
Write-Host 'Copy MinimalOutfits.dll and the MinimalOutfits folder into Tequila''s mods folder.'
