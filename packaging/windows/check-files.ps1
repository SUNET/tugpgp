# Embedded in the installer and uninstaller. Checks whether existing Tugpgp
# files in the current user's install directory are locked by a running process.
$ErrorActionPreference = 'Stop'
$dir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\Tugpgp'

foreach ($name in 'tugpgp.exe', 'LICENSE', 'uninstall.exe') {
    $file = Join-Path $dir $name
    if (Test-Path -LiteralPath $file) {
        try {
            $stream = [IO.File]::Open($file, 'Open', 'ReadWrite', 'None')
        } catch [IO.IOException] {
            # Let the wizard offer Retry for a Windows sharing violation.
            if (($_.Exception.HResult -band 0xffff) -ne 32) { throw }
            Write-Output "File in use: $file"
            exit 32
        }
        $stream.Dispose()
    }
}
exit 0
