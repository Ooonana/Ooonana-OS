# Read the existing release script's output. The WSL process owns all build decisions.
function New-IsoBuildState([string[]]$Options) {
    [hashtable]::Synchronized(@{
        Watch = [Diagnostics.Stopwatch]::StartNew()
        Stage = 0
        Since = [timespan]::Zero
        Detail = 'Starting Ubuntu and checking build storage'
        Edition = if ($Options -ccontains '--without-chromium') { 'Full i3 Slim' } else { 'Full i3' }
        Mode = if ($Options -ccontains '--preflight-only') { 'Preflight only' }
               elseif ($Options -ccontains '--resume-after-iso') { 'Resume ISO' }
               elseif ($Options -ccontains '--resume-after-rootfs') { 'Resume rootfs' }
               elseif ($Options -ccontains '--without-chromium') { 'No Chromium' }
               else { 'Chromium' }
        Version = ''
        Packages = ''
        Size = ''
        Percent = $null
        Estimate = ''
        Failure = ''
        Firmware = ''
        Tail = [Collections.Generic.Queue[string]]::new()
        Output = ''
        Digest = ''
        Preflight = $false
        Plain = $false
        Complete = $false
        Done = $false
        ExitCode = 1
    })
}

function Update-IsoBuildState($State, [string]$Line) {
    # Keep diagnostic text intact in the log. Never replay terminal controls in the panel.
    $text = ($Line -replace '\x1b\[[0-?]*[ -/]*[@-~]' -replace '[\x00-\x1f\x7f-\x9f]', ' ').Trim()
    if (!$text -or $text -match '^([.-]+|OK)$') { return }
    $State.Tail.Enqueue($text)
    if ($State.Tail.Count -gt 6) { [void]$State.Tail.Dequeue() }
    switch -Regex ($text) {
        '^\[(?:2-)?([1-7])/7\] (.+)$' {
            $State.Stage = [int]$Matches[1]
            $State.Firmware = ''
            $State.Since = $State.Watch.Elapsed
            $State.Percent = $null
            $State.Detail = @('', 'Checking packages, startup scripts and desktop tests',
                'Preparing the base Linux system', 'Installing desktop packages and firmware',
                'Creating live and installer filesystems', 'Preparing the bootable image',
                'Checking memory and preparing verification media', 'Publishing verified files')[$State.Stage]
            if ($text.StartsWith('[2-5/7]')) { $State.Detail = 'Reusing the completed ISO' }
            return
        }
        '^OOONANA_RELEASE_REPO_OK (\d+) packages; (\d+) dependency nodes' {
            $State.Packages = "$($Matches[1]) packages"
            $State.Detail = "Signed repository ready  /  $($Matches[2]) dependency nodes"
            if ($text -match 'full-i3-repo-([\d.]+)-signed') { $State.Version = $Matches[1] }
            return
        }
        '^xorriso\s*:\s*UPDATE\s*:\s*(\d+(?:\.\d+)?)% done' {
            if ($State.Stage -eq 5) {
                $State.Percent = [Math]::Min(100.0, [double]$Matches[1])
                $State.Estimate = if ($text -match 'estimate finish .*?(\d\d:\d\d:\d\d)') { "Finish ~$($Matches[1])" } else { '' }
            }
            return
        }
        'release ISO size gate passed: (\d+) bytes' {
            $State.Size = '{0:N2} GiB ISO' -f ([long]$Matches[1] / 1GB)
            $State.Percent = $null
            $State.Detail = 'Image written and size checked'
            return
        }
        '^ISO: (.+)$' { $State.Output = $Matches[1]; return }
        '^([a-f0-9]{64})\s+.*\.iso$' { $State.Digest = $Matches[1]; return }
        '^OOONANA_RELEASE_PREFLIGHT_OK$' { $State.Preflight = $true; return }
        '^OOONANA_REBUILD_COMPLETE$' { $State.Complete = $true; return }
        '^\[verify\] Testing (BIOS|UEFI) startup in QEMU' {
            $State.Firmware = $Matches[1]
            $State.Detail = 'Waiting for the GRUB live menu'
            return
        }
        '^PASS: (bios|uefi) boot' {
            $State.Firmware = ''
            $State.Detail = $Matches[1].ToUpperInvariant() + ' boot passed'
            return
        }
        '^FAIL:' {
            # Preserve the specific first failure before a generic wrapper error.
            if (!$State.Failure) { $State.Failure = $text }
            $State.Percent = $null
            $State.Detail = $State.Failure
            return
        }
        '^\[resume\] Verified pending ISO' { $State.Detail = 'Pending ISO checksum verified'; return }
        '^\[verify\] QEMU will use' { $State.Detail = 'Checking the kernel, build inputs and signed packages'; return }
        '^Reusing completed scratch and full rootfs' { $State.Stage = 3; $State.Detail = $text; return }
        '^\[storage\]' { $State.Detail = 'Checking build inputs and signed packages'; return }
        '^\[verify\] RAM KiB:' { $State.Detail = 'Checking Windows and WSL memory budgets'; return }
        '^runtime audit: scripts=(\d+) elf=(\d+) errors=(\d+)' {
            $State.Detail = "Runtime audit  /  $($Matches[1]) scripts, $($Matches[2]) binaries, $($Matches[3]) errors"
            return
        }
        default {
            $State.Detail = $text -replace '^\[(ooonana|verify|cache|iso|qemu-service|promote|resume)\] ', '' -replace ': /(?:mnt|var|tmp)/.*$', ''
        }
    }
}

function Format-IsoBuildFrame($State, [int]$Width, [int]$Tick, [string]$Memory) {
    $reset = "`e[0m"
    $gold = "`e[1;93m"
    $green = "`e[92m"
    $dim = "`e[90m"
    $accent = $gold
    # Fixed-width ASCII also works while wsl.exe changes the console code page.
    $icon = '|/-\'[$Tick % 4]
    $elapsed = $State.Watch.Elapsed
    $stage = $State.Stage
    $title = @('Preparing build', 'Preflight', 'Building the base system', 'Building the i3 desktop',
        'Creating live images', 'Writing the ISO', 'Verifying the ISO', 'Saving the release')[$stage]
    $detail = $State.Detail
    if ($State.Firmware) { $title = "$($State.Firmware) boot check" }
    if ($State.Done) {
        if ($State.ExitCode -ne 0) {
            $icon = '!'
            $accent = "`e[1;91m"
            $title = "Stopped  /  $title"
            if ($State.Failure -match 'free Windows RAM') { $detail = 'Windows had less than 1 GiB of free memory.' }
        } else {
            $icon = '+'
            $accent = $green
            $title = if ($State.Preflight) { 'Preflight passed' } elseif ($State.Complete) { 'ISO ready' } else { 'Finished' }
            if ($State.Preflight) { $detail = 'Checks passed. No ISO was built or replaced.' }
            if ($State.Complete) { $detail = 'The verified image and checksum are ready.' }
        }
    }
    $cell = [math]::Floor(([math]::Min(98, $Width) - 10) / 7)
    $span = [int]($cell * 7 + 6)
    $brand = "Ooonana OS  /  $($State.Edition)"
    if ($State.Version) { $brand += "  $($State.Version)" }
    $time = $elapsed.ToString('hh\:mm\:ss')
    "  $accent$icon  $reset`e[1m$($brand.PadRight($span - 11))$reset$time"

    # Each segment represents one stage, never a made-up percentage of total time.
    $bars = @()
    $labels = @()
    $names = 'Check', 'Base', 'Desktop', 'Images', 'ISO', 'Verify', 'Release'
    for ($i = 1; $i -le 7; $i++) {
        $tint = $dim
        $bar = '-' * $cell
        if ($i -lt $stage) {
            $tint = $green
            $bar = '=' * $cell
        } elseif ($i -eq $stage) {
            $tint = $accent
            if ($State.Done) { $bar = '=' * $cell }
            elseif ($null -ne $State.Percent) {
                $bar = ('=' * [int][math]::Floor($cell * $State.Percent / 100)).PadRight($cell, '-')
            } else {
                $offset = [math]::Abs(($Tick % (2 * ($cell - 3))) - ($cell - 3))
                $bar = $bar.Remove($offset, 3).Insert($offset, '===')
            }
        }
        $bars += "$tint$bar$reset"
        $name = $names[$i - 1]
        $labels += $tint + $name.PadLeft([int][math]::Floor(($cell + $name.Length) / 2)).PadRight($cell) + $reset
    }
    '  ' + ($bars -join ' ')
    '  ' + ($labels -join ' ')
    ''
    $prefix = if ($stage -and $State.Mode -ne 'Preflight only') { "$stage/7  " } else { '' }
    $duration = ($elapsed - $State.Since).ToString('hh\:mm\:ss')
    "  $accent$prefix$reset$($title.PadRight($span - $prefix.Length - 8))$dim$duration$reset"
    if ($null -ne $State.Percent -and !$State.Done) {
        $pct = '{0:F2}%' -f $State.Percent
        $length = $span - 11 - $State.Estimate.Length
        $filled = [int][math]::Floor($length * $State.Percent / 100)
        "  $gold$('=' * $filled)$dim$('-' * ($length - $filled))$reset  $($pct.PadLeft(7))  $($State.Estimate)"
    } else {
        # A full-width character can wrap the line on a CJK console.
        $detail = $detail -replace '[^\x20-\x7e]', '?'
        if ($detail.Length -gt $span) { $detail = $detail.Substring(0, $span - 3) + '...' }
        "  $detail"
    }
    $facts = @(@($State.Mode, $State.Packages, $Memory, $State.Size) | Where-Object { $_ })
    while ($facts.Count -gt 1 -and ($facts -join '  |  ').Length -gt $span) {
        $facts = @($facts[1..($facts.Count - 1)])
    }
    "  $dim$($facts -join '  |  ')$reset"
}

function Show-IsoBuildProgress($State) {
    $ErrorActionPreference = 'Stop'
    $memory = ''
    $nextSample = 0
    $previousWidth = 0
    $previous = @()
    $tick = 0
    do {
        if ($State.Plain) { return }
        $width = [Console]::WindowWidth
        if ($width -lt 60 -or [Console]::WindowHeight -lt 12) { return }
        if ($State.Watch.Elapsed.TotalSeconds -ge $nextSample -and !$State.Done) {
            try {
                $free = (Get-CimInstance Win32_OperatingSystem -Property FreePhysicalMemory -OperationTimeoutSec 2 -ErrorAction Stop).FreePhysicalMemory
                $memory = '{0:N1} GiB RAM free' -f ($free / 1MB)
            } catch { $memory = '' }
            $nextSample = $State.Watch.Elapsed.TotalSeconds + 5
        }
        $snapshot = $State.Clone()
        $lines = @(Format-IsoBuildFrame $snapshot $width $tick $memory)
        if ($previousWidth -ne $width) {
            # Reserve the rows once. On resize the terminal may have reflowed them.
            [Console]::Write(($lines -join "`r`n") + "`r`n")
        } else {
            # Return to the same anchor after each changed row. No scrollback or screen clear.
            $paint = ''
            for ($row = 0; $row -lt $lines.Count; $row++) {
                if ($previous[$row] -ceq $lines[$row]) { continue }
                $up = $lines.Count - $row
                $paint += "`r`e[${up}A$($lines[$row])`e[K`r`e[${up}B"
            }
            [Console]::Write($paint)
        }
        $previous = $lines
        $previousWidth = $width
        $tick++
        if (!$snapshot.Done) { Start-Sleep -Milliseconds 120 }
    } until ($snapshot.Done)
}

function Write-IsoBuildResult($State, $LogPath, [string[]]$Options) {
    if ($State.ExitCode -ne 0) {
        if ($State.Failure) { Write-Host "  $($State.Failure)" }
        else { foreach ($message in $State.Tail) { Write-Host "  $message" } }
        if ($State.Stage -eq 6 -and $State.Failure -match 'free Windows RAM|verification needs .*guest RAM') {
            Write-Host 'Free up Windows memory, then resume verification. Aim for 4 GiB available for disk verification.'
            $keep = @($Options | Where-Object { $_ -cin '--without-chromium', '--personal-cursor', '--public-cursor' })
            $resume = "& 'C:\Ooonana\ooonana-os\Build-ISO.ps1' --resume-after-iso"
            if ($keep) { $resume += ' ' + ($keep -join ' ') }
            if ($Options -cmatch '^--(repo|build-dir|release-dir|verify-|skip-)') {
                Write-Host '  Keep your original build options, remove --replace-checkpoint or --resume-after-rootfs and use --resume-after-iso.'
            } else { Write-Host "  $resume" }
        }
    } elseif ($State.Complete) {
        Write-Host "  ISO     $($State.Output -replace '^/mnt/c/', 'C:/' -replace '/', '\')"
        Write-Host "  SHA256  $($State.Digest)"
    }
    Write-Host "  Log     $LogPath"
}
