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
& wsl.exe -d Ubuntu -u root --cd $source --exec env "OOONANA_STORAGE_ROOT=$linuxStorage" bash scripts/run-iso-build-wsl.sh @args
exit $LASTEXITCODE
