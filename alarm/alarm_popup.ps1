param(
    [string]$SoundPath = "C:\Windows\Media\Alarm01.wav",
    [string]$Title = "Alarm"
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Subclassed Form that never steals focus (WS_EX_NOACTIVATE)
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System;
using System.Windows.Forms;

public class NoFocusForm : Form {
    protected override bool ShowWithoutActivation {
        get { return true; }
    }
    protected override CreateParams CreateParams {
        get {
            CreateParams cp = base.CreateParams;
            // WS_EX_NOACTIVATE (0x08000000) | WS_EX_TOPMOST (0x00000008) | WS_EX_TOOLWINDOW (0x00000080)
            cp.ExStyle |= 0x08000000 | 0x00000008 | 0x00000080;
            return cp;
        }
    }
}
"@

# Save state file relative to wherever this script lives (e.g., your Dropbox folder)
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$stateFile = Join-Path $scriptDir "snooze_mins.txt"

$script:snoozeMinutes = 10
if (Test-Path $stateFile) {
    $saved = (Get-Content $stateFile -Raw).Trim()
    if ($saved -match '^\d+$' -and [int]$saved -ge 1) {
        $script:snoozeMinutes = [int]$saved
    }
}

# Track initial trigger time for the live elapsed counter
$script:startTime = Get-Date

# Target second monitor if available; fall back to primary
$screens = [System.Windows.Forms.Screen]::AllScreens
$targetScreen = if ($screens.Count -gt 1) {
    $screens | Where-Object { -not $_.Primary } | Select-Object -First 1
} else {
    [System.Windows.Forms.Screen]::PrimaryScreen
}

# Build the popup window
$form = New-Object NoFocusForm
$form.Size = New-Object System.Drawing.Size(340, 115)
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedToolWindow
$form.ControlBox = $false
$form.TopMost = $true
$form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
$form.ForeColor = [System.Drawing.Color]::White
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual

$workArea = $targetScreen.WorkingArea
$x = $workArea.Right - $form.Width - 15
$y = $workArea.Bottom - $form.Height - 15
$form.Location = New-Object System.Drawing.Point($x, $y)

# Alarm Title + Live Elapsed Counter Label
$label = New-Object System.Windows.Forms.Label
$label.Text = "$Title (0h 0m 0s)"
$label.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$label.Location = New-Object System.Drawing.Point(15, 14)
$label.Size = New-Object System.Drawing.Size(310, 46)
$form.Controls.Add($label)

# Timers & Audio Player
$player = New-Object System.Media.SoundPlayer $SoundPath
$snoozeTimer = New-Object System.Windows.Forms.Timer
$elapsedTimer = New-Object System.Windows.Forms.Timer
$elapsedTimer.Interval = 1000

$updateElapsed = {
    $diff = (Get-Date) - $script:startTime
    $totalHours = [int][Math]::Floor($diff.TotalHours)
    $label.Text = "$Title ($($totalHours)h $($diff.Minutes)m $($diff.Seconds)s)"
}
$elapsedTimer.Add_Tick($updateElapsed)

# Snooze Button
$snoozeBtn = New-Object System.Windows.Forms.Button
$snoozeBtn.Text = "Snooze ($($script:snoozeMinutes)m)"
$snoozeBtn.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$snoozeBtn.BackColor = [System.Drawing.Color]::FromArgb(50, 75, 110)
$snoozeBtn.ForeColor = [System.Drawing.Color]::White
$snoozeBtn.Location = New-Object System.Drawing.Point(110, 72)
$snoozeBtn.Size = New-Object System.Drawing.Size(115, 28)

# Scroll: 1m normal, 5m while holding Shift
$snoozeBtn.Add_MouseWheel({
    param($sender, $e)
    $isShift = ([System.Windows.Forms.Control]::ModifierKeys -band [System.Windows.Forms.Keys]::Shift) -ne 0
    $step = if ($isShift) { 5 } else { 1 }

    if ($e.Delta -gt 0) {
        $script:snoozeMinutes += $step
    } elseif ($e.Delta -lt 0) {
        $script:snoozeMinutes = [Math]::Max(1, $script:snoozeMinutes - $step)
    }
    $snoozeBtn.Text = "Snooze ($($script:snoozeMinutes)m)"
})

# Right-click on Snooze button resets to default 10m
$snoozeBtn.Add_MouseUp({
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
        $script:snoozeMinutes = 10
        $snoozeBtn.Text = "Snooze (10m)"
    }
})

# Left-click: Save preference, stop audio, hide popup, and start snooze countdown
$snoozeBtn.Add_Click({
    Set-Content -Path $stateFile -Value $script:snoozeMinutes -NoNewline
    $player.Stop()
    $elapsedTimer.Stop()
    $form.Hide()
    $snoozeTimer.Interval = $script:snoozeMinutes * 60 * 1000
    $snoozeTimer.Start()
})
$form.Controls.Add($snoozeBtn)

# Re-show popup, update elapsed text immediately, and resume audio
$snoozeTimer.Add_Tick({
    $snoozeTimer.Stop()
    & $updateElapsed
    $elapsedTimer.Start()
    $form.Show()
    $player.PlayLooping()
})

# Dismiss Button
$dismissBtn = New-Object System.Windows.Forms.Button
$dismissBtn.Text = "Dismiss"
$dismissBtn.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$dismissBtn.BackColor = [System.Drawing.Color]::FromArgb(60, 60, 60)
$dismissBtn.ForeColor = [System.Drawing.Color]::White
$dismissBtn.Location = New-Object System.Drawing.Point(235, 72)
$dismissBtn.Size = New-Object System.Drawing.Size(90, 28)
$dismissBtn.Add_Click({
    $snoozeTimer.Stop()
    $elapsedTimer.Stop()
    $form.Close()
})
$form.Controls.Add($dismissBtn)

# Start ringing and timers
$player.PlayLooping()
$elapsedTimer.Start()
[System.Windows.Forms.Application]::Run($form)

# Cleanup on exit
$snoozeTimer.Dispose()
$elapsedTimer.Dispose()
$player.Stop()
$player.Dispose()

