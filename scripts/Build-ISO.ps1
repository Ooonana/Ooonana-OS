# The launcher lives with the checkout. Build artifacts live outside OneDrive.
$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $PSScriptRoot
$storage = $env:OOONANA_STORAGE_ROOT
if (-not $storage) { $storage = 'C:\Ooonana\ooonana-os' }
if ($storage -cmatch '^/mnt/c/') { $storage = 'C:\' + $storage.Substring(7).Replace('/', '\') }
if ($storage -notmatch '^C:\\[^\\]' -or $storage.Substring(2).Contains(':') -or
    $storage -match '[\r\n]' -or [IO.Path]::GetFullPath($storage) -ne $storage) {
    throw 'Use an absolute C:\ path for OOONANA_STORAGE_ROOT.'
}
foreach ($relative in @('', 'build', 'build-storage', 'build-storage\release-stage.ext4',
                        'build-storage\release-stage.identity', 'release-current')) {
    $path = if ($relative) { Join-Path $storage $relative } else { $storage }
    while ($path -and $path -ne 'C:\') {
        $item = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue -Force
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Build storage cannot use a junction or symbolic link at $path"
        }
        $path = Split-Path -Path $path -Parent
    }
}
if (-not (Test-Path -LiteralPath $storage -PathType Container)) {
    throw "Prepare the build inputs in $storage first."
}
$linuxStorage = '/mnt/c/' + $storage.Substring(3).Replace('\', '/')
$buildArgs = @($args | Where-Object { $_ -cne '--plain' })
$wslArgs = @('-d', 'Ubuntu', '-u', 'root', '--cd', $source, '--exec', 'env',
    "OOONANA_STORAGE_ROOT=$linuxStorage", 'bash', 'scripts/run-iso-build-wsl.sh') + $buildArgs
$helpRequested = $args -ccontains '--help' -or $args -ccontains '-h'
if ($helpRequested) { Write-Host '  --plain            Print every build line without the live display' }

# Leave the WSL process in the foreground so Ctrl+C still reaches the builder.
$PSNativeCommandUseErrorActionPreference = $false
# The C: shortcut can itself be piped to Tee-Object or another command.
$piped = (Get-PSCallStack).Where({
    $_.Command -eq 'Build-ISO.ps1' -and $_.InvocationInfo.PipelineLength -gt 1
})
if ($helpRequested -or $args -ccontains '--plain' -or $env:NO_COLOR -or $env:TERM -eq 'dumb' -or
    $PSVersionTable.PSVersion.Major -lt 7 -or !$Host.UI.SupportsVirtualTerminal -or
    [Console]::IsOutputRedirected -or $piped -or
    [Console]::WindowWidth -lt 60 -or [Console]::WindowHeight -lt 12) {
    & wsl.exe @wslArgs
    exit $LASTEXITCODE
}

$display = Join-Path $PSScriptRoot 'lib/iso-progress.ps1'
. $display
$state = New-IsoBuildState $buildArgs
$logDir = Join-Path $storage 'logs'
$logPath = Join-Path $logDir ("iso-{0:yyyyMMdd-HHmmss-fff}-{1}.log" -f (Get-Date), $PID)
$renderer = $null
$writer = $null
$task = $null
$code = 1
try {
    try {
        [void][IO.Directory]::CreateDirectory($logDir)
        $writer = [IO.StreamWriter]::new($logPath, $false, [Text.UTF8Encoding]::new($false))
        $writer.AutoFlush = $true
        Write-Host "  Build log  $logPath"
        # Only the renderer writes to the console. It can animate even when WSL is silent.
        $renderer = [powershell]::Create()
        [void]$renderer.AddScript('param($file, $state) . $file; Show-IsoBuildProgress $state').AddArgument($display).AddArgument($state)
        $task = $renderer.BeginInvoke()
    } catch {
        Write-Warning "Live display unavailable. Using plain output. $_"
        & wsl.exe @wslArgs
        exit $LASTEXITCODE
    }
    & wsl.exe @wslArgs 2>&1 | ForEach-Object {
        $line = [string]$_
        # A log or rendering error must not interrupt the build or change its exit code.
        try {
            if (!$state.Plain) { $writer.WriteLine($line) }
            if (!$state.Plain) { Update-IsoBuildState $state $line }
            if ($task.IsCompleted) { Write-Host $line }
        } catch {
            $state.Plain = $true
            [void]$task.AsyncWaitHandle.WaitOne()
            Write-Warning "Continuing with plain output. $_"
            Write-Host $line
        }
    }
    $code = $LASTEXITCODE
} finally {
    $state.ExitCode = $code
    $state.Done = $true
    if ($task) {
        try { [void]$renderer.EndInvoke($task) }
        catch { Write-Warning "Display stopped. $_" }
    }
    if ($renderer) { $renderer.Dispose() }
    if ($writer) {
        try { $writer.Dispose() } catch { Write-Warning "Could not finish the build log. $_" }
    }
}
if (!$state.Plain) { Write-IsoBuildResult $state $logPath $buildArgs }
exit $code
