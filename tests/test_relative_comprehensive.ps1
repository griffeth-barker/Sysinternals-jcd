# Comprehensive relative-path tests — mirrors shell-version/tests/test_relative_comprehensive.sh

param()

. (Join-Path $PSScriptRoot 'test_helpers.ps1')

$testRoot = Join-Path $env:TEMP 'jcd_test_relative'
Remove-TestTree $testRoot

Write-Host "Setting up relative-path test tree..."
#
# Tree:
#   root/
#     parent/
#       current/
#         child1/
#         child2/
#         sibling_search/
#       uncle/
#         cousin/
#     grandparent_dir/
#
New-TestTree $testRoot @(
    'parent'
    'parent\current'
    'parent\current\child1'
    'parent\current\child2'
    'parent\current\sibling_search'
    'parent\uncle'
    'parent\uncle\cousin'
    'grandparent_dir'
)

$current = Join-Path $testRoot 'parent\current'
$parent  = Join-Path $testRoot 'parent'
$uncle   = Join-Path $testRoot 'parent\uncle'

Write-Host "Running relative-path tests..."

# Test 1: Basic down-tree match from current
Assert-Match -Description "Test 1: down-tree exact match 'child1'" `
    -Pattern 'child1' -ExpectedSubstring 'child1' -WorkingDir $current

# Test 2: Down-tree match from parent
Assert-Match -Description "Test 2: 'child2' visible from parent" `
    -Pattern 'child2' -ExpectedSubstring 'child2' -WorkingDir $parent

# Test 3: Up-tree match — find 'parent' from inside current
Assert-Match -Description "Test 3: up-tree match for 'parent'" `
    -Pattern 'parent' -ExpectedSubstring 'parent' -WorkingDir $current

# Test 4: Up-tree partial match
Assert-Match -Description "Test 4: up-tree partial match 'unc' finds 'uncle'" `
    -Pattern 'unc' -ExpectedSubstring 'uncle' -WorkingDir (Join-Path $uncle 'cousin')

# Test 5: Sibling via up+down
Assert-Match -Description "Test 5: 'uncle' found from inside current (cross-branch)" `
    -Pattern 'uncle' -ExpectedSubstring 'uncle' -WorkingDir $current

# Test 6: Deep up-tree search
Assert-Match -Description "Test 6: 'grandparent_dir' found from deep inside tree" `
    -Pattern 'grandparent' -ExpectedSubstring 'grandparent_dir' `
    -WorkingDir (Join-Path $current 'child1')

# Test 7: Exact match preferred over partial
Assert-Match -Description "Test 7: exact 'uncle' preferred over 'uncle\cousin' partial" `
    -Pattern 'uncle' -ExpectedSubstring 'uncle' -WorkingDir $current -Index 0

# Test 8: Multiple results via index cycling
Assert-Match -Description "Test 8: index 0 returns a result for 'child'" `
    -Pattern 'child' -ExpectedSubstring 'child' -WorkingDir $current -Index 0

# Test 9: No match for bad pattern
Assert-NoMatch -Description "Test 9: no match for 'zzznomatch'" `
    -Pattern 'zzznomatch' -WorkingDir $current

# Test 10: Match across multiple depth levels (cousin)
Assert-Match -Description "Test 10: 'cousin' found from current (depth 3)" `
    -Pattern 'cousin' -ExpectedSubstring 'cousin' -WorkingDir $current

# Cleanup
Remove-TestTree $testRoot

return Get-TestResults
