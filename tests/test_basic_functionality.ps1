# Basic jcd functionality tests — mirrors shell-version/tests/verify_basic_functionality.py

param()

. (Join-Path $PSScriptRoot 'test_helpers.ps1')

$testRoot = Join-Path $env:TEMP 'jcd_test_basic'
Remove-TestTree $testRoot

Write-Host "Setting up test directory tree..."
New-TestTree $testRoot @(
    'alpha'
    'alpha\sub1'
    'alpha\sub2'
    'beta'
    'beta\alpha'
    'gamma'
    'gamma\delta'
    'gamma\delta\epsilon'
    'projects'
    'projects\src'
    'projects\src\main'
    'projects\tests'
    'CaseSensitive'
    'casesensitive'
)

$alpha   = Join-Path $testRoot 'alpha'
$beta    = Join-Path $testRoot 'beta'
$gamma   = Join-Path $testRoot 'gamma'
$proj    = Join-Path $testRoot 'projects'
$projSrc = Join-Path $proj 'src'

Write-Host "Running basic functionality tests..."

# --- Exact down-tree match ---
Assert-Match -Description "Exact match of immediate subdirectory" `
    -Pattern 'alpha' -ExpectedSubstring 'alpha' -WorkingDir $testRoot

Assert-Match -Description "Exact match of 'beta'" `
    -Pattern 'beta' -ExpectedSubstring 'beta' -WorkingDir $testRoot

Assert-Match -Description "Exact match of 'gamma'" `
    -Pattern 'gamma' -ExpectedSubstring 'gamma' -WorkingDir $testRoot

# --- Partial/prefix match ---
Assert-Match -Description "Prefix match: 'alp' finds 'alpha'" `
    -Pattern 'alp' -ExpectedSubstring 'alpha' -WorkingDir $testRoot

Assert-Match -Description "Partial match: 'amm' finds 'gamma'" `
    -Pattern 'amm' -ExpectedSubstring 'gamma' -WorkingDir $testRoot

# --- Down-tree search ---
Assert-Match -Description "Deep match: 'epsilon' found several levels down" `
    -Pattern 'epsilon' -ExpectedSubstring 'epsilon' -WorkingDir $testRoot

Assert-Match -Description "Deep match: 'delta' found under gamma" `
    -Pattern 'delta' -ExpectedSubstring 'delta' -WorkingDir $testRoot

# --- Up-tree match ---
Assert-Match -Description "Up-tree match: from beta\alpha searching 'beta'" `
    -Pattern 'beta' -ExpectedSubstring 'beta' -WorkingDir (Join-Path $beta 'alpha')

Assert-Match -Description "Up-tree match: from gamma\delta searching 'gamma'" `
    -Pattern 'gamma' -ExpectedSubstring 'gamma' `
    -WorkingDir (Join-Path $gamma 'delta')

# --- Path pattern ---
Assert-Match -Description "Path pattern: 'projects\src' matches projects\src" `
    -Pattern 'projects\src' -ExpectedSubstring 'src' -WorkingDir $testRoot

Assert-Match -Description "Path pattern with forward slash: 'projects/src'" `
    -Pattern 'projects/src' -ExpectedSubstring 'src' -WorkingDir $testRoot

# --- Case sensitivity ---
Assert-Match -Description "Case-sensitive: 'CaseSensitive' finds exact case" `
    -Pattern 'CaseSensitive' -ExpectedSubstring 'CaseSensitive' -WorkingDir $testRoot

Assert-Match -Description "Case-insensitive -i: 'casesensitive' finds 'CaseSensitive'" `
    -Pattern 'casesensitive' -ExpectedSubstring 'CaseSensitive' `
    -WorkingDir $testRoot -CaseInsensitive $true

# --- Index cycling ---
Assert-Match -Description "Index 0: first match" `
    -Pattern 'alpha' -ExpectedSubstring 'alpha' -WorkingDir $testRoot -Index 0

# --- No match ---
Assert-NoMatch -Description "No match for non-existent pattern 'zzznomatch'" `
    -Pattern 'zzznomatch' -WorkingDir $testRoot

# Cleanup
Remove-TestTree $testRoot

return Get-TestResults
