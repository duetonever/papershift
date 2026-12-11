param(
    [string]$GodotConsole = "D:\外国语学院2024级翻译班林港\Godot_v4.7.1-stable_win64_console.exe",
    [string]$ProjectDir = "E:\project\paper-shift-impostor-desk",
    [string]$AltAppDataRoot = "E:\project\_godot_templates",
    [switch]$SkipGate
)

$ErrorActionPreference = "Stop"

if (-not $SkipGate) {
    Write-Host "=== Step 1: Running Full Pre-Export Verification Gate (ai_gate.ps1 -Full) ===" -ForegroundColor Cyan
    & (Join-Path $ProjectDir "scripts\ai_gate.ps1") -Full -GodotConsole $GodotConsole -ProjectDir $ProjectDir
    if ($LASTEXITCODE -ne 0) {
        throw "AI verification gate failed! Aborting playtest export."
    }
}

$winDir = Join-Path $ProjectDir "builds\windows"
$webDir = Join-Path $ProjectDir "builds\web"
$pckDir = Join-Path $ProjectDir "builds\pack"
foreach ($d in @($winDir, $webDir)) {
    if (Test-Path $d) { Remove-Item $d -Recurse -Force }
}
New-Item -ItemType Directory -Force -Path $winDir, $webDir, $pckDir | Out-Null

Write-Host "=== Step 2: Exporting Standalone PCK Pack (Zero-Template) ===" -ForegroundColor Cyan
& $GodotConsole --headless --path $ProjectDir --export-pack "Windows Desktop" (Join-Path $pckDir "PaperShiftImpostorDesk.pck")
if ($LASTEXITCODE -ne 0) {
    throw "Standalone PCK export failed."
}

$defaultTplDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.1.stable"
$altTplDir = Join-Path $AltAppDataRoot "Godot\export_templates\4.7.1.stable"
$useAppData = $env:APPDATA
$tplDir = ""
if (Test-Path (Join-Path $defaultTplDir "windows_release_x86_64.exe")) {
    $tplDir = $defaultTplDir
} elseif (Test-Path (Join-Path $altTplDir "windows_release_x86_64.exe")) {
    $tplDir = $altTplDir
    $useAppData = $AltAppDataRoot
}

if ($tplDir -ne "") {
    Write-Host "=== Step 3: Exporting Windows Desktop & Web (itch.io) Release Playtest Builds ===" -ForegroundColor Cyan
    Write-Host "Using export templates at: $tplDir" -ForegroundColor DarkCyan
    $prevAppData = $env:APPDATA
    try {
        $env:APPDATA = $useAppData
        & $GodotConsole --headless --path $ProjectDir --export-release "Windows Desktop" (Join-Path $winDir "PaperShiftImpostorDesk.exe")
        if ($LASTEXITCODE -ne 0) { throw "Windows Desktop export failed." }

        & $GodotConsole --headless --path $ProjectDir --export-release "Web (itch.io)" (Join-Path $webDir "index.html")
        if ($LASTEXITCODE -ne 0) { throw "Web (itch.io) export failed." }
    } finally {
        $env:APPDATA = $prevAppData
    }

    $winZip = Join-Path $ProjectDir "builds\PaperShift_Windows_Playtest.zip"
    $webZip = Join-Path $ProjectDir "builds\PaperShift_itchio_Web.zip"
    if (Test-Path $winZip) { Remove-Item $winZip -Force }
    if (Test-Path $webZip) { Remove-Item $webZip -Force }
    Compress-Archive -Path (Join-Path $winDir "*") -DestinationPath $winZip
    Compress-Archive -Path (Join-Path $webDir "*") -DestinationPath $webZip
    Write-Host "SUCCESS! Created playtest packages:" -ForegroundColor Green
    Write-Host " - $winZip"
    Write-Host " - $webZip"
} else {
    Write-Warning "Godot 4.7.1.stable export templates not found in $defaultTplDir or $altTplDir"
    Write-Host "Install Godot 4.7.1.stable export templates and re-run this script to build .exe and itch.io Web zip." -ForegroundColor Yellow
}
