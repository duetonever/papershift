param(
    [string]$GodotConsole = "D:\外国语学院2024级翻译班林港\Godot_v4.7.1-stable_win64_console.exe",
    [string]$ProjectDir = "E:\project\paper-shift-impostor-desk"
)

$ErrorActionPreference = "Stop"

Write-Host "=== Step 1: Running Layer-1 Headless Unit Tests ===" -ForegroundColor Cyan
& $GodotConsole --headless --path $ProjectDir --script res://tests/run_tests.gd
if ($LASTEXITCODE -ne 0) {
    throw "Unit tests failed! Aborting export."
}

$winDir = Join-Path $ProjectDir "builds\windows"
$webDir = Join-Path $ProjectDir "builds\web"
$pckDir = Join-Path $ProjectDir "builds\pack"
New-Item -ItemType Directory -Force -Path $winDir, $webDir, $pckDir | Out-Null

Write-Host "=== Step 2: Exporting Standalone PCK Pack (Zero-Template) ===" -ForegroundColor Cyan
& $GodotConsole --headless --path $ProjectDir --export-pack "Windows Desktop" (Join-Path $pckDir "PaperShiftImpostorDesk.pck")

$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.1.stable"
if (Test-Path $tplDir) {
    Write-Host "=== Step 3: Exporting Windows Desktop & Web (itch.io) Release Builds ===" -ForegroundColor Cyan
    & $GodotConsole --headless --path $ProjectDir --export-release "Windows Desktop" (Join-Path $winDir "PaperShiftImpostorDesk.exe")
    & $GodotConsole --headless --path $ProjectDir --export-release "Web (itch.io)" (Join-Path $webDir "index.html")

    $winZip = Join-Path $ProjectDir "builds\PaperShift_Windows_Playtest.zip"
    $webZip = Join-Path $ProjectDir "builds\PaperShift_itchio_Web.zip"
    if (Test-Path $winZip) { Remove-Item $winZip -Force }
    if (Test-Path $webZip) { Remove-Item $webZip -Force }
    Compress-Archive -Path (Join-Path $winDir "*") -DestinationPath $winZip
    Compress-Archive -Path (Join-Path $webDir "*") -DestinationPath $webZip
    Write-Host "SUCCESS! Created:" -ForegroundColor Green
    Write-Host " - $winZip"
    Write-Host " - $webZip"
} else {
    Write-Warning "Godot 4.7.1.stable export templates not found at: $tplDir"
    Write-Host "Open Godot 4.7.1 Editor -> Editor -> Manage Export Templates -> Download and Install, then re-run this script to build .exe and itch.io Web zip." -ForegroundColor Yellow
}
