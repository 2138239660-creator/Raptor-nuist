param([Parameter(Mandatory=$true)][string]$Job)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$j = Get-Content -LiteralPath $Job -Raw -Encoding UTF8 | ConvertFrom-Json

if (-not ("DlgCap" -as [type])) {
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class DlgCap {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr p);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr h, EnumProc cb, IntPtr p);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr SendMessageT(IntPtr h, uint m, IntPtr w, StringBuilder l);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  public static List<string> Texts = new List<string>();

  static string DlgText(IntPtr dlg) {
    StringBuilder sb = new StringBuilder();
    EnumChildWindows(dlg, (ch,cl) => {
      StringBuilder cc = new StringBuilder(64); GetClassNameW(ch,cc,64);
      if (cc.ToString() == "Static") {
        StringBuilder tt = new StringBuilder(2048);
        SendMessageT(ch, 0x000D, (IntPtr)2048, tt);
        if (tt.Length > 0) sb.Append(tt.ToString()).Append(" / ");
      }
      return true;
    }, IntPtr.Zero);
    return sb.ToString();
  }

  public static int KillDialogs(uint pid) {
    int clicked = 0;
    EnumWindows((h,l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p != pid) return true;
      StringBuilder c = new StringBuilder(64); GetClassNameW(h,c,64);
      if (c.ToString() == "#32770") {
        string t = DlgText(h);
        if (t.Length > 0 && !Texts.Contains(t)) Texts.Add(t);
        EnumChildWindows(h, (ch,cl) => {
          StringBuilder cc = new StringBuilder(64); GetClassNameW(ch,cc,64);
          if (cc.ToString() == "Button") { PostMessage(ch, 0x00F5, IntPtr.Zero, IntPtr.Zero); clicked++; return false; }
          return true;
        }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return clicked;
  }
}
"@
}

$outFile = $j.out
$inFile = $j.input
$timeout = 20
if ($j.timeout) { $timeout = [int]$j.timeout }

if ($outFile -and (Test-Path -LiteralPath $outFile)) { Remove-Item -LiteralPath $outFile -Force }
if ($inFile -and -not (Test-Path -LiteralPath $inFile)) {
    [System.IO.File]::WriteAllText($inFile, "", (New-Object System.Text.ASCIIEncoding))
}

[DlgCap]::Texts.Clear()
$argList = @($j.rap)
if ($inFile -and $outFile) { $argList += @('/run', $inFile, $outFile) }

$proc = Start-Process -FilePath $j.exe -ArgumentList $argList -PassThru
$deadline = (Get-Date).AddSeconds($timeout)
$clicks = 0
while ((Get-Date) -lt $deadline) {
    if ($proc.HasExited) { break }
    Start-Sleep -Milliseconds 350
    $clicks += [DlgCap]::KillDialogs([uint32]$proc.Id)
}
$exited = $proc.HasExited
if (-not $exited) { try { $proc.Kill() } catch {} }
Start-Sleep -Milliseconds 400

$body = ""
if ($outFile -and (Test-Path -LiteralPath $outFile)) {
    $body = (Get-Content -LiteralPath $outFile -Raw)
    if ($body -eq $null) { $body = "" }
}
$res = [pscustomobject]@{
    ok      = $true
    exited  = $exited
    dialogs = [string[]]([DlgCap]::Texts.ToArray())
    output  = [string]$body
}
$resultPath = $Job + ".result"
[System.IO.File]::WriteAllText($resultPath, ($res | ConvertTo-Json -Compress -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
Write-Output "DONE"
