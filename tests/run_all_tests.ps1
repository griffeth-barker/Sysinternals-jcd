# JCD Windows Test Runner
# Usage: .\tests\run_all_tests.ps1 (from win-version/ with binary already built)

$ErrorActionPreference = 'Continue'

$testDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$totalPass = 0
$totalFail = 0

$testScripts = @(
    'test_basic_functionality.ps1'
    'test_relative_comprehensive.ps1'
    'test_ignore_functionality.ps1'
)

foreach ($script in $testScripts) {
    $scriptPath = Join-Path $testDir $script
    if (-not (Test-Path $scriptPath)) {
        Write-Host "WARNING: test script not found: $script" -ForegroundColor Yellow
        continue
    }

    Write-Host ""
    Write-Host "=== Running $script ===" -ForegroundColor Cyan

    $result = & $scriptPath
    $pass = $result.Pass
    $fail = $result.Fail

    $totalPass += $pass
    $totalFail += $fail

    if ($fail -eq 0) {
        Write-Host "$script: $pass passed" -ForegroundColor Green
    } else {
        Write-Host "$script: $pass passed, $fail FAILED" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "======================================" -ForegroundColor Cyan
Write-Host "TOTAL: $totalPass passed, $totalFail failed" -ForegroundColor $(if ($totalFail -eq 0) { 'Green' } else { 'Red' })

exit $(if ($totalFail -eq 0) { 0 } else { 1 })
