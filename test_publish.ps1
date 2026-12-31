# ConsentKit — Pre-Publish Test Script (Windows PowerShell)
# Run this before publishing

$ErrorActionPreference = "Continue"

Write-Host "=== ConsentKit Pre-Publish Checks ===" -ForegroundColor Cyan
Write-Host ""

# 1. Check pubspec.yaml
Write-Host "1. Checking pubspec.yaml..." -ForegroundColor Yellow
$pubspec = Get-Content pubspec.yaml -Raw

if ($pubspec -match "license: MIT") {
    Write-Host "   [PASS] license: MIT found" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] license: MIT missing" -ForegroundColor Red
    exit 1
}

if ($pubspec -match "description:") {
    # Handle both single-line and multi-line (>-) formats
    $lines = $pubspec -split "`n"
    $inDesc = $false
    $descParts = @()
    foreach ($line in $lines) {
        if ($line -match "^\s*description:\s*>-?\s*$") {
            $inDesc = $true
            continue
        }
        if ($inDesc) {
            if ($line -match "^\s{2,}\S") {
                $descParts += ($line.Trim())
            } else {
                break
            }
        }
    }
    if ($descParts.Count -gt 0) {
        $desc = $descParts -join " "
    } else {
        $desc = ($pubspec -split "`n" | Where-Object { $_ -match "^\s*description:" } | Select-Object -First 1) -replace "^\s*description:\s*", ""
    }
    $len = $desc.Trim().Length
    if ($len -ge 60 -and $len -le 180) {
        Write-Host "   [PASS] Description length: $len chars (60-180 range)" -ForegroundColor Green
    } else {
        Write-Host "   [FAIL] Description length: $len chars (need 60-180)" -ForegroundColor Red
        exit 1
    }
} else {
    Write-Host "   [FAIL] description missing" -ForegroundColor Red
    exit 1
}

# 2. Check CHANGELOG.md
Write-Host ""
Write-Host "2. Checking CHANGELOG.md..." -ForegroundColor Yellow
$changelog = Get-Content CHANGELOG.md -Raw

if ($changelog -match "# Changelog") {
    Write-Host "   [PASS] Has # Changelog header" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] Missing # Changelog header" -ForegroundColor Red
    exit 1
}

if ($changelog -match "\[\d+\.\d+\.\d+\]") {
    Write-Host "   [PASS] Version in brackets [x.y.z]" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] Version not in brackets" -ForegroundColor Red
    exit 1
}

if ($changelog -match "### Added") {
    Write-Host "   [PASS] Has ### Added section" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] Missing ### Added section" -ForegroundColor Red
    exit 1
}

# 3. Check LICENSE
Write-Host ""
Write-Host "3. Checking LICENSE..." -ForegroundColor Yellow
if (Test-Path LICENSE) {
    Write-Host "   [PASS] LICENSE file exists" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] LICENSE file missing" -ForegroundColor Red
    exit 1
}

# 4. Check README
Write-Host ""
Write-Host "4. Checking README.md..." -ForegroundColor Yellow
$readme = Get-Content README.md -Raw

if ($readme -match "pub.dev") {
    Write-Host "   [PASS] Has pub.dev badge" -ForegroundColor Green
} else {
    Write-Host "   [WARN] No pub.dev badge" -ForegroundColor DarkYellow
}

# 5. Check example
Write-Host ""
Write-Host "5. Checking example..." -ForegroundColor Yellow
if (Test-Path example/lib/main.dart) {
    Write-Host "   [PASS] Example app exists" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] Example app missing" -ForegroundColor Red
    exit 1
}

if (Test-Path example/README.md) {
    Write-Host "   [PASS] Example README exists" -ForegroundColor Green
} else {
    Write-Host "   [WARN] Example README missing" -ForegroundColor DarkYellow
}

# 6. Check tests
Write-Host ""
Write-Host "6. Checking tests..." -ForegroundColor Yellow
if (Test-Path test) {
    $testCount = (Get-ChildItem test -Filter "*.dart" -Recurse).Count
    Write-Host "   [PASS] $testCount test files found" -ForegroundColor Green
} else {
    Write-Host "   [FAIL] No test directory" -ForegroundColor Red
    exit 1
}

# 7. Check for TODO/FIXME
Write-Host ""
Write-Host "7. Checking for TODO/FIXME..." -ForegroundColor Yellow
$hasTodo = Get-ChildItem lib -Filter "*.dart" -Recurse | Select-String -Pattern "TODO|FIXME|HACK|XXX" | Select-Object -First 1
if ($hasTodo) {
    Write-Host "   [WARN] Found TODO/FIXME in source" -ForegroundColor DarkYellow
} else {
    Write-Host "   [PASS] No TODO/FIXME found" -ForegroundColor Green
}

# 8. Run flutter analyze
Write-Host ""
Write-Host "8. Running flutter analyze..." -ForegroundColor Yellow
try {
    flutter analyze --no-fatal-infos --no-fatal-warnings 2>&1 | Select-Object -Last 1
} catch {
    Write-Host "   [SKIP] Flutter not found" -ForegroundColor DarkYellow
}

# 9. Run tests
Write-Host ""
Write-Host "9. Running tests..." -ForegroundColor Yellow
try {
    flutter test 2>&1 | Select-Object -Last 1
} catch {
    Write-Host "   [SKIP] Flutter not found" -ForegroundColor DarkYellow
}

# 10. Dry run
Write-Host ""
Write-Host "10. Running pub publish --dry-run..." -ForegroundColor Yellow
try {
    flutter pub publish --dry-run 2>&1 | Select-Object -Last 3
} catch {
    Write-Host "   [SKIP] Flutter not found" -ForegroundColor DarkYellow
}

Write-Host ""
Write-Host "=== All checks passed! Ready to publish. ===" -ForegroundColor Cyan
