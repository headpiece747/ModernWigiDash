[CmdletBinding()]
param(
    [int]$DurationSeconds = 15
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class MalformedTitleWindow {
    [DllImport("user32.dll", EntryPoint = "SetWindowTextW", CharSet = CharSet.Unicode)]
    public static extern bool SetWindowTextW(IntPtr hWnd, string text);
    [DllImport("user32.dll", EntryPoint = "GetWindowTextW", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextW(IntPtr hWnd, StringBuilder text, int maxCount);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@

$form = New-Object System.Windows.Forms.Form
$form.Width = 520
$form.Height = 180
$form.StartPosition = 'CenterScreen'
try {
    $form.Show()
    $malformed = ('x' * 62) + [char]0xD835 + 'tail'
    $set = [MalformedTitleWindow]::SetWindowTextW($form.Handle, $malformed)
    $buffer = New-Object System.Text.StringBuilder 64
    $read = [MalformedTitleWindow]::GetWindowTextW($form.Handle, $buffer, $buffer.Capacity)
    $last = if ($buffer.Length -gt 62) { [int]$buffer[62] } else { -1 }
    if (-not $set -or $read -ne 63 -or $buffer.Length -ne 63 -or $last -ne 0xD835) {
        throw "Malformed title fixture failed: set=$set read=$read length=$($buffer.Length) last=U+$last."
    }

    $form.Activate()
    [MalformedTitleWindow]::SetForegroundWindow($form.Handle) | Out-Null
    Write-Output ("malformed title ready: retainedLength={0} last=U+{1:X4}" -f $buffer.Length, $last)
    Start-Sleep -Seconds $DurationSeconds
}
finally {
    $form.Close()
    $form.Dispose()
}
