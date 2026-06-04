# Shared test helpers — dot-source this file from each test script

$script:PassCount = 0
$script:FailCount = 0

function Get-JcdBinary {
    $candidates = @(
        (Join-Path (Split-Path -Parent (Split-Path -Parent $PSCommandPath)) 'target\release\jcd.exe')
        (Join-Path (Split-Path -Parent (Split-Path -Parent $PSCommandPath)) 'target\debug\jcd.exe')
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    Write-Error "jcd.exe not found. Run 'cargo build --release' first."
    exit 1
}

function Assert-Match {
    param(
        [string]$Description,
        [string]$Pattern,
        [string]$ExpectedSubstring,   # expected to be contained in the result
        [string]$WorkingDir,
        [bool]$CaseInsensitive = $false,
        [int]$Index = 0
    )

    $binary = Get-JcdBinary
    $prevDir = Get-Location
    try {
        Set-Location -LiteralPath $WorkingDir
        if ($CaseInsensitive) {
            $result = & $binary '-i' $Pattern $Index '--quiet' 2>$null
        } else {
            $result = & $binary $Pattern $Index '--quiet' 2>$null
        }

        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrEmpty($result)) {
            Write-Host "  FAIL: $Description" -ForegroundColor Red
            Write-Host "        Pattern '$Pattern' returned no match (expected to contain '$ExpectedSubstring')"
            $script:FailCount++
            return
        }

        $result = $result.Trim()
        if ($result -like "*$ExpectedSubstring*") {
            Write-Host "  PASS: $Description" -ForegroundColor Green
            $script:PassCount++
        } else {
            Write-Host "  FAIL: $Description" -ForegroundColor Red
            Write-Host "        Got: '$result'"
            Write-Host "        Expected to contain: '$ExpectedSubstring'"
            $script:FailCount++
        }
    } finally {
        Set-Location -LiteralPath $prevDir
    }
}

function Assert-NoMatch {
    param(
        [string]$Description,
        [string]$Pattern,
        [string]$WorkingDir,
        [int]$Index = 0
    )

    $binary = Get-JcdBinary
    $prevDir = Get-Location
    try {
        Set-Location -LiteralPath $WorkingDir
        $result = & $binary $Pattern $Index '--quiet' 2>$null

        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrEmpty($result)) {
            Write-Host "  PASS: $Description" -ForegroundColor Green
            $script:PassCount++
        } else {
            Write-Host "  FAIL: $Description" -ForegroundColor Red
            Write-Host "        Expected no match but got: '$($result.Trim())'"
            $script:FailCount++
        }
    } finally {
        Set-Location -LiteralPath $prevDir
    }
}

function New-TestTree {
    param([string]$Root, [string[]]$Dirs)
    New-Item -ItemType Directory -Path $Root -Force | Out-Null
    foreach ($d in $Dirs) {
        New-Item -ItemType Directory -Path (Join-Path $Root $d) -Force | Out-Null
    }
}

function Remove-TestTree {
    param([string]$Root)
    if (Test-Path $Root) {
        Remove-Item -Recurse -Force -LiteralPath $Root -ErrorAction SilentlyContinue
    }
}

function Get-TestResults {
    return @{ Pass = $script:PassCount; Fail = $script:FailCount }
}
