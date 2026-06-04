# JCD PowerShell Profile - Enhanced Directory Navigation with Tab Completion
# Usage: Add ". C:\path\to\jcd_profile.ps1" to your $PROFILE

#Requires -Version 5.1

function _Jcd-PrintUsage {
    Write-Host "Usage:"
    Write-Host "  jcd [-i] <directory_pattern>        - Changes directory according to the pattern"
    Write-Host "  jcd -h                               - Display this help message"
    Write-Host ""
    Write-Host "directory_pattern:"
    Write-Host "  jcd <substring>        # Navigate to directory matching substring"
    Write-Host "  jcd <absolute_path>    # Navigate to absolute path (e.g. C:\Users)"
    Write-Host "  jcd <path\pattern>     # Navigate using path-like patterns"
}

function _Jcd-Debug {
    param([string]$Message)
    if ($env:JCD_DEBUG -eq '1') {
        Write-Host "DEBUG: $Message" -ForegroundColor DarkGray
    }
}

function _Jcd-GetBinary {
    # Honour explicit override first
    if ($env:JCD_BINARY) {
        return $env:JCD_BINARY
    }

    # Look for jcd.exe next to this script
    $sideBySide = Join-Path $PSScriptRoot 'jcd.exe'
    if (Test-Path $sideBySide) {
        return $sideBySide
    }

    # Fall back to PATH
    $fromPath = Get-Command 'jcd.exe' -ErrorAction SilentlyContinue
    if ($fromPath) {
        return $fromPath.Source
    }

    return $null
}

function _Jcd-GetMatches {
    <#
        Calls the jcd binary repeatedly (index 0, 1, 2, ...) to collect all
        matching directory paths for the given pattern.  Returns a string array.
    #>
    param(
        [string]$Pattern,
        [bool]$CaseInsensitive = $false
    )

    $binary = _Jcd-GetBinary
    if (-not $binary) { return @() }

    $results = [System.Collections.Generic.List[string]]::new()
    $idx = 0

    while ($idx -lt 100) {
        if ($CaseInsensitive) {
            $output = & $binary '-i' $Pattern $idx '--quiet' 2>$null
        } else {
            $output = & $binary $Pattern $idx '--quiet' 2>$null
        }

        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrEmpty($output)) { break }
        _Jcd-Debug "match #${idx}: '$output'"
        $results.Add($output.Trim())
        $idx++
    }

    return $results.ToArray()
}

function _Jcd-SearchWithAnimation {
    <#
        Runs the jcd binary search in a background runspace while optionally
        displaying a dots animation on stderr (only shown if the search takes
        longer than 20ms, matching the Rust binary's own threshold).

        Returns a string array of matching paths.
    #>
    param(
        [string]$Pattern,
        [bool]$CaseInsensitive = $false
    )

    $binaryPath = _Jcd-GetBinary
    if (-not $binaryPath) { return @() }

    # Thread-safe collection for results from background runspace
    $resultBag  = [System.Collections.Concurrent.ConcurrentBag[string]]::new()
    $doneEvent  = [System.Threading.ManualResetEventSlim]::new($false)

    # --- Background runspace: run the binary iteratively ---
    $workRs = [runspacefactory]::CreateRunspace()
    $workRs.Open()
    $workPs = [powershell]::Create()
    $workPs.Runspace = $workRs
    [void]$workPs.AddScript({
        param($bin, $pat, $ci, $bag, $done)
        $idx = 0
        while ($idx -lt 100) {
            if ($ci) {
                $out = & $bin '-i' $pat $idx '--quiet' 2>$null
            } else {
                $out = & $bin $pat $idx '--quiet' 2>$null
            }
            if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrEmpty($out)) { break }
            $bag.Add($out.Trim())
            $idx++
        }
        $done.Set()
    }).AddParameters(@{
        bin  = $binaryPath
        pat  = $Pattern
        ci   = $CaseInsensitive
        bag  = $resultBag
        done = $doneEvent
    })
    $workHandle = $workPs.BeginInvoke()

    # --- Main thread: poll, then optionally animate ---
    $sw          = [System.Diagnostics.Stopwatch]::StartNew()
    $animRs      = $null
    $animPs      = $null
    $animHandle  = $null

    # Poll every 20ms; start animation only if the search takes longer than 20ms
    while (-not $doneEvent.Wait(20)) {
        if (-not $animRs -and $sw.ElapsedMilliseconds -ge 20) {
            $animRs = [runspacefactory]::CreateRunspace()
            $animRs.Open()
            $animPs = [powershell]::Create()
            $animPs.Runspace = $animRs
            [void]$animPs.AddScript({
                $frames = @(' .', ' ..', ' ...')
                $i = 0
                while ($true) {
                    [Console]::Error.Write("`r" + $frames[$i % 3])
                    $i++
                    [System.Threading.Thread]::Sleep(200)
                }
            })
            $animHandle = $animPs.BeginInvoke()
        }
    }

    # Collect results and clean up work runspace
    try { $workPs.EndInvoke($workHandle) } catch { }
    $workPs.Dispose()
    $workRs.Close()
    $workRs.Dispose()

    # Stop animation if it was started
    if ($animRs) {
        $animPs.Stop()
        try { $animPs.EndInvoke($animHandle) } catch { }
        [Console]::Error.Write("`r          `r")   # clear animation line
        $animPs.Dispose()
        $animRs.Close()
        $animRs.Dispose()
    }

    return @($resultBag)
}

function jcd {
    [CmdletBinding()]
    param(
        [switch]$i,
        [switch]$h,
        [Parameter(Position = 0)]
        [string]$SearchTerm
    )

    if ($h -or $SearchTerm -eq '-h' -or $SearchTerm -eq '--help') {
        _Jcd-PrintUsage
        return
    }

    if ([string]::IsNullOrEmpty($SearchTerm)) {
        _Jcd-PrintUsage
        return
    }

    $binary = _Jcd-GetBinary
    if (-not $binary) {
        Write-Error "Error: jcd.exe not found. Set `$env:JCD_BINARY or place jcd.exe on PATH."
        return
    }

    # Fast-path: pure parent-directory navigation handled directly in the shell,
    # matching the bash version's early-exit cases for common patterns.
    switch ($SearchTerm) {
        '..'           { Set-Location '..'           ; return }
        '../..'        { Set-Location '../..'        ; return }
        '../../..'     { Set-Location '../../..'     ; return }
        '../../../..'  { Set-Location '../../../..'  ; return }
        '.'            { return }
    }

    # Fast-path: trailing separator means the user pressed Enter on a completion
    # result — navigate directly without invoking the binary.
    if ($SearchTerm -match '[/\\]$') {
        $dirWithoutSep = $SearchTerm.TrimEnd('\', '/')
        if (Test-Path -LiteralPath $dirWithoutSep -PathType Container) {
            Set-Location -LiteralPath $dirWithoutSep
            return
        }
        # Fall through to binary search when path doesn't exist as-is
    }

    _Jcd-Debug "Searching for '$SearchTerm' (case-insensitive: $($i.IsPresent))"

    if ($i) {
        $dest = & $binary '-i' $SearchTerm 0 2>$null
    } else {
        $dest = & $binary $SearchTerm 0 2>$null
    }

    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrEmpty($dest)) {
        Write-Host "No directories found matching '$SearchTerm'"
        return
    }

    Set-Location -LiteralPath $dest.Trim()
}

# ---------------------------------------------------------------------------
# Tab completion
# PSReadLine calls this scriptblock once per Tab press on a fresh pattern.
# It caches all returned CompletionResult objects and cycles through them
# on subsequent Tab presses — the bash state-machine is not needed here.
# ---------------------------------------------------------------------------

Register-ArgumentCompleter -CommandName 'jcd' -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)

    _Jcd-Debug "Completer called: wordToComplete='$wordToComplete'"

    # Detect -i flag anywhere in the current command line
    $caseInsensitive = $false
    foreach ($element in $commandAst.CommandElements) {
        if ($element.ToString() -eq '-i') {
            $caseInsensitive = $true
            break
        }
    }

    # Trailing-separator mode: list immediate subdirectories of the resolved path.
    # This mirrors the bash wrapper's leaf-directory exploration triggered by '/'.
    if ($wordToComplete -match '[/\\]$') {
        $dirPath = $wordToComplete.TrimEnd('\', '/')
        if (Test-Path -LiteralPath $dirPath -PathType Container) {
            _Jcd-Debug "Trailing separator: listing subdirs of '$dirPath'"
            $subdirs = Get-ChildItem -LiteralPath $dirPath -Directory -ErrorAction SilentlyContinue |
                       Sort-Object Name
            foreach ($sub in $subdirs) {
                $fp = $sub.FullName
                [System.Management.Automation.CompletionResult]::new(
                    $fp, $fp, 'ParameterValue', $fp
                )
            }
            return
        }
    }

    # Run the binary search with an animated busy indicator for slow searches
    $allMatches = _Jcd-SearchWithAnimation -Pattern $wordToComplete -CaseInsensitive $caseInsensitive

    _Jcd-Debug "Completer returning $($allMatches.Count) matches"

    foreach ($m in $allMatches) {
        [System.Management.Automation.CompletionResult]::new(
            $m, $m, 'ParameterValue', $m
        )
    }
}

# ---------------------------------------------------------------------------
# Key bindings
# PSReadLine ships with Tab → TabCompleteNext and Shift+Tab → TabCompleteBackward
# as defaults.  Explicitly registering them makes this profile self-contained
# and ensures the bindings survive user PSReadLine configuration overrides.
# ---------------------------------------------------------------------------

if (Get-Module -Name PSReadLine -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler -Key Tab       -Function TabCompleteNext
    Set-PSReadLineKeyHandler -Key Shift+Tab -Function TabCompleteBackward
}
