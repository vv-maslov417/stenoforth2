Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class WZ {
 public delegate bool EnumProc(IntPtr h, IntPtr l);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
 [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint c);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr SendMessageStr(IntPtr h, uint m, IntPtr w, StringBuilder l);
 [DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
 [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
 [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
 public struct RECT { public int L,T,R,B; }
 public struct POINT { public int X,Y; }
 public static List<IntPtr> Tops(uint pid){ var r=new List<IntPtr>(); EnumWindows((h,l)=>{ uint p; GetWindowThreadProcessId(h,out p); if(p==pid) r.Add(h); return true; }, IntPtr.Zero); return r; }
}
"@
function ClassOf($h){ $sb=New-Object Text.StringBuilder 128; [void][WZ]::GetClassNameW($h,$sb,128); $sb.ToString() }
function TxtOf($h){ $sb=New-Object Text.StringBuilder 256; [void][WZ]::GetWindowTextW($h,$sb,256); $sb.ToString() }
function ReadText($h){ $sb=New-Object Text.StringBuilder 1024; [void][WZ]::SendMessageStr($h,0x000D,[IntPtr]1024,$sb); $sb.ToString() }
function FindChild($main,$pred){ $stack=New-Object System.Collections.Stack; $stack.Push($main); while($stack.Count -gt 0){ $h=[IntPtr]$stack.Pop(); $ch=[WZ]::GetWindow($h,5); while($ch -ne [IntPtr]::Zero){ if(& $pred $ch){ return $ch }; $stack.Push($ch); $ch=[WZ]::GetWindow($ch,2) } }; [IntPtr]::Zero }
function FindDlg($procId,$title){ foreach($h in [WZ]::Tops([uint32]$procId)){ if((ClassOf $h) -eq '#32770' -and (TxtOf $h) -eq $title){ return $h } }; [IntPtr]::Zero }

$fail=@()
$p=Start-Process -FilePath 'G:\spf430-min\spf430.exe' -ArgumentList 'G:\spf430-min\lib\ext\gui-designer.f' -WorkingDirectory 'G:\spf430-min' -PassThru
Start-Sleep -Milliseconds 1500
$main=(Get-Process -Id $p.Id).MainWindowHandle
$btn=FindChild $main { param($h) (ClassOf $h) -eq 'Button' -and (TxtOf $h) -eq 'Справка F1' }
"help-btn=$btn"
if($btn -eq [IntPtr]::Zero){ $fail += 'no-button' }
else {
  $cr=New-Object WZ+RECT; [void][WZ]::GetClientRect($main,[ref]$cr)
  $br=New-Object WZ+RECT; [void][WZ]::GetWindowRect($btn,[ref]$br)
  $pt=New-Object WZ+POINT; $pt.X=0; $pt.Y=0; [void][WZ]::ClientToScreen($main,[ref]$pt)
  $bx1=$br.L-$pt.X; $by1=$br.T-$pt.Y; $bx2=$br.R-$pt.X; $by2=$br.B-$pt.Y
  "btn-rect=$bx1,$by1-$bx2,$by2 client=$($cr.R)x$($cr.B)"
  if($bx1 -lt 0 -or $by1 -lt 0 -or $bx2 -gt $cr.R -or $by2 -gt $cr.B){ $fail += 'overflow' }
  [void][WZ]::SendMessageW($btn,0x00F5,[IntPtr]::Zero,[IntPtr]::Zero)
  [void][WZ]::PostMessageW($main,0,[IntPtr]::Zero,[IntPtr]::Zero)
  Start-Sleep -Milliseconds 900
  $dlg=FindDlg $p.Id 'Справка GUI-дизайнер'
  "dialog-btn=$dlg"
  if($dlg -eq [IntPtr]::Zero){ $fail += 'no-dialog-button' }
  else {
    $stab=FindChild $dlg { param($h) (ClassOf $h) -eq 'Static' -and (ReadText $h).Length -gt 10 }
    $msg=ReadText $stab
    "help-text=[$($msg -replace "`r?`n",' | ')]"
    foreach($needle in @('ЛКМ','Shift/Ctrl','Z-order','F5','GD 3')){ if($msg -notmatch [regex]::Escape($needle)){ $fail += "missing:$needle" } }
    [void][WZ]::SendMessageW($dlg,0x0010,[IntPtr]::Zero,[IntPtr]::Zero)
    Start-Sleep -Milliseconds 600
    if((FindDlg $p.Id 'Справка GUI-дизайнер') -ne [IntPtr]::Zero){ $fail += 'dialog-not-closed' }
  }
  $canvas=FindChild $main { param($h) (ClassOf $h) -eq 'GdCanvas' }
  "canvas=$canvas"
  if($canvas -eq [IntPtr]::Zero){ $fail += 'no-canvas' }
  else {
    [void][WZ]::PostMessageW($canvas,0x0100,[IntPtr]112,[IntPtr]::Zero)
    [void][WZ]::PostMessageW($main,0,[IntPtr]::Zero,[IntPtr]::Zero)
    Start-Sleep -Milliseconds 900
    $dlg2=FindDlg $p.Id 'Справка GUI-дизайнер'
    "dialog-f1=$dlg2"
    if($dlg2 -eq [IntPtr]::Zero){ $fail += 'no-dialog-f1' }
    else { [void][WZ]::SendMessageW($dlg2,0x0010,[IntPtr]::Zero,[IntPtr]::Zero); Start-Sleep -Milliseconds 500 }
  }
}
if(-not $p.HasExited){ Stop-Process -Id $p.Id -Force }
if($fail.Count -eq 0){ 'HELP_GUI_OK' } else { 'HELP_GUI_FAIL: ' + ($fail -join ',') }
