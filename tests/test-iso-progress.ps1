# Run with pwsh -NoProfile -File tests/test-iso-progress.ps1. No WSL or ISO build needed.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../scripts/lib/iso-progress.ps1')

function Assert-Panel([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

function Get-TestFrame($State, [int]$Width, [int]$Tick) {
    $rows = @(Format-IsoBuildFrame $State.Clone() $Width $Tick '12.2 GiB RAM free')
    Assert-Panel ($rows.Count -eq 7) 'The display must always reserve seven rows'
    foreach ($row in $rows) {
        $plain = $row -replace '\x1b\[[0-9;]+m', ''
        Assert-Panel ($plain.Length -lt $Width) "Line wraps in $Width columns: $plain"
        Assert-Panel ($plain -notmatch '[\x00-\x1f]') 'Unexpected control sequence'
        Assert-Panel ($plain -notmatch '[^\x20-\x7e]') 'Panel requires a specific console code page'
        $plain
    }
}

$state = New-IsoBuildState @()
Update-IsoBuildState $state 'OOONANA_RELEASE_REPO_OK 737 packages; 634 dependency nodes; /mnt/c/storage/build/full-i3-repo-0.10.13.1-signed/generations/example'
Update-IsoBuildState $state '[3/7] Full rootfs'
$first = Get-TestFrame $state 80 1
$next = Get-TestFrame $state 80 2
Assert-Panel ($first[1] -ne $next[1]) 'Activity animation froze'
Assert-Panel ($first[0].Contains('0.10.13.1') -and $first[6].Contains('737 packages')) 'Missing package details'
Assert-Panel ($first[4].Contains('3/7') -and $first[5] -notmatch '%') 'An unmeasured stage must not show a percentage'
Update-IsoBuildState $state ("`e[2J" + 'very long diagnostic ' * 15)
$null = Get-TestFrame $state 60 0
Update-IsoBuildState $state '[5/7] ISO'
Update-IsoBuildState $state 'xorriso : UPDATE :  74.41% done, estimate finish Fri Jan 01 22:28:36 2027'
foreach ($width in 60, 64, 80, 100, 150) {
    $rows = Get-TestFrame $state $width 5
    Assert-Panel ($rows[5] -match '74[.,]41%.*22:28:36') 'Lost ISO progress or estimate'
}
Update-IsoBuildState $state 'xorriso : UPDATE :  99.97% done'
Assert-Panel (!$state.Estimate) 'Stale finish time'
Update-IsoBuildState $state '[ooonana] release ISO size gate passed: 2690701312 bytes (< 4500000000)'
Update-IsoBuildState $state '[6/7] Verification'
Assert-Panel ($null -eq $state.Percent -and $state.Size -match 'GiB ISO') 'Stale ISO progress'
Update-IsoBuildState $state 'FAIL: keep at least 1 GiB immediately free Windows RAM, independent of WSL resident credit'
Update-IsoBuildState $state 'FAIL: disk media preparation failed'
$state.Done = $true
$result = (Write-IsoBuildResult $state 'test.log' @('--without-chromium', '--personal-cursor') 6>&1) -join ' '
Assert-Panel ($result -match '1 GiB.*--resume-after-iso --without-chromium --personal-cursor') 'Missing recovery hint'
Assert-Panel ((Get-TestFrame $state 60 0)[4] -match 'Stopped') 'Failed build looked successful'

$state = New-IsoBuildState @('--resume-after-iso')
Update-IsoBuildState $state '[6/7] Verification'
foreach ($firmware in 'BIOS', 'UEFI') {
    Update-IsoBuildState $state "[verify] Testing $firmware startup in QEMU"
    Update-IsoBuildState $state '[verify] Live kernel started, waiting for rootfs'
    foreach ($tick in 0..3) {
        $frame = Get-TestFrame $state 60 $tick
        Assert-Panel ($frame[4].Contains("$firmware boot check") -and $frame[5].Contains("waiting for rootfs")) 'Missing firmware check detail'
    }
    Update-IsoBuildState $state "PASS: $firmware boot"
    Assert-Panel (!$state.Firmware) 'Stale firmware status'
}

$state = New-IsoBuildState @('--resume-after-iso')
Update-IsoBuildState $state '[2-5/7] Reusing completed ISO: /tmp/example'
Assert-Panel ($state.Stage -eq 5) 'Resume skipped the wrong stages'
Update-IsoBuildState $state '[7/7] Promote'
Update-IsoBuildState $state 'ISO: /mnt/c/releases/ooonana-full-i3.iso (100 bytes)'
Update-IsoBuildState $state ('a'*64 + '  ooonana-full-i3.iso')
Update-IsoBuildState $state 'OOONANA_REBUILD_COMPLETE'
$state.ExitCode = 0
$state.Done = $true
$result = (Write-IsoBuildResult $state 'test.log' @() 6>&1) -join ' '
Assert-Panel ($result.Contains('C:\releases\ooonana-full-i3.iso') -and $result.Contains('a'*64)) 'Missing image path or checksum'
Assert-Panel ((Get-TestFrame $state 60 0)[4].Contains('ISO ready')) 'Missing success status'

$state = New-IsoBuildState @('--preflight-only', '--without-chromium')
Update-IsoBuildState $state '[1/7] Preflight'
Update-IsoBuildState $state 'OOONANA_RELEASE_PREFLIGHT_OK'
$state.ExitCode = 0
$state.Done = $true
Assert-Panel ((Get-TestFrame $state 60 0)[4].Contains('Preflight passed')) 'Preflight incorrectly reported a build'
Write-Output 'ok iso-progress'
