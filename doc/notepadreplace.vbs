Set WshShell = WScript.CreateObject("WScript.Shell")
Set args = WScript.Arguments
Q = Chr(34)
BS = "\"

' args(0) is the notepad.exe path; everything after it is the file,
' possibly split on spaces, so glue it back together.
f = ""
For i = 1 To args.Count - 1
    If f <> "" Then f = f & " "
    f = f & args(i)
Next
f = Replace(f, Q, "")

mintty = Q & WshShell.ExpandEnvironmentStrings("%USERPROFILE%") & "\AppData\Local\wsltty\bin\mintty.exe" & Q
cfg = Q & WshShell.ExpandEnvironmentStrings("%APPDATA%") & "\wsltty" & Q

If f = "" Then
    shellCmd = "nvim"
    title = "Neovim"
Else
    ' escape single quotes for the zsh single-quoted string
    esc = Replace(f, "'", "'" & BS & "''")
    ' nvim -- "$(wslpath -u 'C:\path with spaces\file.txt')"
    shellCmd = "nvim -- " & BS & Q & "$(wslpath -u '" & esc & "')" & BS & Q
    title = "Neovim - " & f
End If

sCmd = mintty & " --Title " & Q & title & Q & _
       " --WSL=Debian --configdir=" & cfg & _
       " -e zsh --login -c " & Q & shellCmd & Q

WshShell.Run sCmd
