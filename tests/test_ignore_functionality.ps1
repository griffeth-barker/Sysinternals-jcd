# Ignore-pattern tests — mirrors shell-version/tests/test_ignore_functionality.sh

param()

. (Join-Path $PSScriptRoot 'test_helpers.ps1')

$testRoot = Join-Path $env:TEMP 'jcd_test_ignore'
Remove-TestTree $testRoot

Write-Host "Setting up ignore test tree..."
New-TestTree $testRoot @(
    'visible'
    'node_modules'
    'node_modules\some_package'
    '.git'
    '.git\objects'
    'target'
    'target\release'
    'visible\nested_visible'
)

Write-Host "Running ignore-pattern tests..."

# --- Without ignore file: everything is visible ---
Assert-Match -Description "Without ignore: 'node_modules' is found" `
    -Pattern 'node_modules' -ExpectedSubstring 'node_modules' -WorkingDir $testRoot

Assert-Match -Description "Without ignore: '.git' is found" `
    -Pattern '.git' -ExpectedSubstring '.git' -WorkingDir $testRoot

# --- With local .jcdignore: ignored dirs are hidden ---
$ignoreFile = Join-Path $testRoot '.jcdignore'
@'
# Ignore common noise directories
node_modules
^\.git$
^target$
'@ | Set-Content -Path $ignoreFile -Encoding UTF8

Assert-NoMatch -Description "With ignore: 'node_modules' is hidden" `
    -Pattern 'node_modules' -WorkingDir $testRoot

Assert-NoMatch -Description "With ignore: 'target' is hidden" `
    -Pattern 'target' -WorkingDir $testRoot

Assert-Match -Description "With ignore: 'visible' is still found" `
    -Pattern 'visible' -ExpectedSubstring 'visible' -WorkingDir $testRoot

Assert-Match -Description "With ignore: 'nested_visible' is still found" `
    -Pattern 'nested_visible' -ExpectedSubstring 'nested_visible' -WorkingDir $testRoot

# --- -x flag bypasses ignore patterns ---
$binary = Get-JcdBinary
$prevDir = Get-Location
Set-Location -LiteralPath $testRoot
$resultWithBypass = & $binary '-x' 'node_modules' 0 '--quiet' 2>$null
Set-Location -LiteralPath $prevDir

if ($LASTEXITCODE -eq 0 -and $resultWithBypass -like '*node_modules*') {
    Write-Host "  PASS: -x flag bypasses ignore (found 'node_modules')" -ForegroundColor Green
    $script:PassCount++
} else {
    Write-Host "  FAIL: -x flag should bypass ignore but 'node_modules' not found" -ForegroundColor Red
    $script:FailCount++
}

# --- Regex pattern in ignore file ---
$ignoreFile2 = Join-Path $testRoot '.jcdignore'
@'
# Regex: ignore directories starting with a dot
^\\.
'@ | Set-Content -Path $ignoreFile2 -Encoding UTF8

Assert-NoMatch -Description "Regex ignore: '.git' hidden by '^\\.' pattern" `
    -Pattern '.git' -WorkingDir $testRoot

Assert-Match -Description "Regex ignore: 'visible' not affected by '^\\.' pattern" `
    -Pattern 'visible' -ExpectedSubstring 'visible' -WorkingDir $testRoot

# Cleanup
Remove-TestTree $testRoot

return Get-TestResults
