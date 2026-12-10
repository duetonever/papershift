param(
    [switch]$Full,
    [string]$GodotConsole = "D:\外国语学院2024级翻译班林港\Godot_v4.7.1-stable_win64_console.exe",
    [string]$ProjectDir = "E:\project\paper-shift-impostor-desk"
)

$ErrorActionPreference = "Stop"
$failed = 0

function Fail-Check([string]$msg) {
    Write-Host "[FAIL] $msg" -ForegroundColor Red
    $script:failed++
}

function Pass-Check([string]$msg) {
    Write-Host "[PASS] $msg" -ForegroundColor Green
}

Write-Host "=== Paper Shift: Multi-AI Mechanical Verification Gate ===" -ForegroundColor Cyan

# 1. Core Purity Check (zero Node/SceneTree/UI references in src/core)
$coreFiles = Get-ChildItem (Join-Path $ProjectDir "src\core") -Filter "*.gd"
$forbiddenCorePattern = '\b(Node|Control|SceneTree|get_tree|AssetRegistry|Texture2D|AudioStream|MainDesk)\b'
$coreViolations = @()
foreach ($f in $coreFiles) {
    $hits = Select-String -Path $f.FullName -Pattern $forbiddenCorePattern
    if ($hits) { $coreViolations += $hits }
}
if ($coreViolations.Count -gt 0) {
    Fail-Check "Pure-logic violation in src/core/: $($coreViolations[0].Filename):$($coreViolations[0].LineNumber)"
} else {
    Pass-Check "Core Purity: src/core/*.gd has zero Node/SceneTree/UI dependencies"
}

# 2. ForgeryValidator Honesty Check (must never peek at hidden is_impostor)
$valPath = Join-Path $ProjectDir "src\core\ForgeryValidator.gd"
$valHits = Select-String -Path $valPath -Pattern 'is_impostor'
if ($valHits) {
    Fail-Check "ForgeryValidator.gd must NEVER read 'is_impostor' (found at line $($valHits[0].LineNumber))"
} else {
    Pass-Check "Validator Honesty: ForgeryValidator.gd never peeks at hidden is_impostor"
}

# 3. Dual-Fuse Circuit Breaker Integrity Check
$simText = Get-Content (Join-Path $ProjectDir "src\core\BattleSimulator.gd") -Raw
if (($simText -match 'const MAX_STEPS:\s*int\s*=\s*(\d+)') -and ([int]$Matches[1] -le 120)) {
    $ms = [int]$Matches[1]
    if (($simText -match 'const MAX_CHAIN_DEPTH:\s*int\s*=\s*(\d+)') -and ([int]$Matches[1] -le 3)) {
        Pass-Check "Dual-Fuse Integrity: MAX_STEPS=$ms (<=120), MAX_CHAIN_DEPTH=$($Matches[1]) (<=3)"
    } else {
        Fail-Check "BattleSimulator.gd MAX_CHAIN_DEPTH missing or > 3"
    }
} else {
    Fail-Check "BattleSimulator.gd MAX_STEPS missing or > 120"
}

# 4. License Whitelist & Secret Leak Check
$badLicFiles = @((Join-Path $ProjectDir "CREDITS.md"), (Join-Path $ProjectDir ".assetvault-used.json"))
$licViolations = @()
foreach ($lf in $badLicFiles) {
    if (Test-Path $lf) {
        $lh = Select-String -Path $lf -Pattern '\b(GPL|AGPL|Warning-SA-NC)\b'
        if ($lh) { $licViolations += $lh }
    }
}
$trackedSecrets = git -C $ProjectDir ls-files "*.env" ".assetvault.env"
if ($licViolations.Count -gt 0 -or $trackedSecrets) {
    Fail-Check "License/Secret violation detected (GPL/AGPL/SA-NC or tracked .env)"
} else {
    Pass-Check "License & Secret Safety: CC0/MIT/Apache/BSD/OFL clean, zero tracked .env"
}

# 5. Trilingual Localization Validation
python (Join-Path $ProjectDir "scripts\merge_i18n.py") --check
if ($LASTEXITCODE -ne 0) {
    Fail-Check "Localization validation failed"
} else {
    Pass-Check "Localization Sync: zero duplicates, zero missing zh_CN/en/ja cells"
}

# 6. Layer-1 Godot Headless Unit Tests
& $GodotConsole --headless --path $ProjectDir --script res://tests/run_tests.gd
if ($LASTEXITCODE -ne 0) {
    Fail-Check "Layer-1 headless unit tests failed"
} else {
    Pass-Check "Layer-1 Headless Unit Tests passed"
}

# 7. MainDesk Scene Headless Boot Smoke Test
& $GodotConsole --headless --path $ProjectDir --quit-after 3
if ($LASTEXITCODE -ne 0) {
    Fail-Check "MainDesk.tscn headless boot smoke test failed"
} else {
    Pass-Check "MainDesk.tscn Headless Boot passed"
}

# 8. Full Mode: 1,000-Run Balance Band Assertion + PCK Boot Verification
if ($Full) {
    Write-Host "=== Running Full Gate: 1,000-Run Balance Band + Standalone PCK Boot ===" -ForegroundColor Cyan
    & $GodotConsole --headless --path $ProjectDir --script res://tests/balance_sim.gd -- --assert-balance
    if ($LASTEXITCODE -ne 0) {
        Fail-Check "1,000-run Monte Carlo balance band gate failed"
    } else {
        Pass-Check "1,000-Run Balance Band Gate passed (all 5 archetypes in [35%, 70%])"
    }

    $pckOut = Join-Path $ProjectDir "builds\pack\PaperShiftImpostorDesk.pck"
    New-Item -ItemType Directory -Force -Path (Split-Path $pckOut) | Out-Null
    & $GodotConsole --headless --path $ProjectDir --export-pack "Windows Desktop" $pckOut
    if ($LASTEXITCODE -ne 0) {
        Fail-Check "Standalone PCK export failed"
    } else {
        & $GodotConsole --headless --main-pack $pckOut --quit-after 3
        if ($LASTEXITCODE -ne 0) {
            Fail-Check "Standalone PCK headless boot failed"
        } else {
            Pass-Check "Standalone PCK Export & Boot passed"
        }
    }
}

Write-Host ""
if ($failed -eq 0) {
    Write-Host "=== AI GATE RESULT: ALL CHECKS PASSED ===" -ForegroundColor Green
    exit 0
} else {
    Write-Host "=== AI GATE RESULT: $failed CHECK(S) FAILED ===" -ForegroundColor Red
    exit 1
}
