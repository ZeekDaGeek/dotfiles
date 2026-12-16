# notepadreplace.ps1
# Take the raw command line, find the script path, skip the next token
# (the notepad.exe path), and keep the rest exactly as written.
$raw = [Environment]::CommandLine
$f = ''
if ($raw -match '(?i)\.ps1"?\s+(?:"[^"]*"|\S+)(?:\s+(.*))?$') {
    $f = ($Matches[1] -replace '"', '').TrimEnd()
}

$mintty = Join-Path $env:USERPROFILE 'AppData\Local\wsltty\bin\mintty.exe'
$cfg    = Join-Path $env:APPDATA 'wsltty'

if ($f -eq '') {
    $shellCmd = 'nvim'
    $title    = 'Neovim'
} else {
    # escape single quotes for the zsh single-quoted string
    $esc      = $f -replace "'", "'\''"
    # nvim -- "$(wslpath -u 'C:\path with spaces\file.txt')"
    $shellCmd = 'nvim -- \"$(wslpath -u ''{0}'')\"' -f $esc
    $title    = "Neovim - $f"
}

$argLine = '--Title "{0}" --WSL=Debian --configdir="{1}" -e zsh --login -c "{2}"' -f $title, $cfg, $shellCmd

Start-Process -FilePath $mintty -ArgumentList $argLine
