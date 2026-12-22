Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class WG {
 public delegate bool EnumProc(IntPtr h, IntPtr l);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
 [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint c);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr SendMessageText(IntPtr h, uint m, IntPtr w, string l);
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
function MakeL($x,$y){ [IntPtr](($x -band 0xFFFF) -bor (($y -band 0xFFFF) -shl 16)) }
function ClassOf($h){ $sb=New-Object Text.StringBuilder 128; [void][WG]::GetClassNameW($h,$sb,128); $sb.ToString() }
function TxtOf($h){ $sb=New-Object Text.StringBuilder 512; [void][WG]::GetWindowTextW($h,$sb,512); $sb.ToString() }
function ReadText($h){ $sb=New-Object Text.StringBuilder 1024; [void][WG]::SendMessageStr($h,0x000D,[IntPtr]1024,$sb); $sb.ToString() }
function FindChildByText($main,$text){ $ch=[WG]::GetWindow($main,5); while($ch -ne [IntPtr]::Zero){ if((TxtOf $ch) -eq $text){ return $ch }; $ch=[WG]::GetWindow($ch,2) }; [IntPtr]::Zero }
function FindCanvas($main){ $ch=[WG]::GetWindow($main,5); while($ch -ne [IntPtr]::Zero){ if((ClassOf $ch) -eq 'GdCanvas'){ return $ch }; $ch=[WG]::GetWindow($ch,2) }; [IntPtr]::Zero }
function FindEdit($main,$cx,$cy){ $pt=New-Object WG+POINT; [void][WG]::ClientToScreen($main,[ref]$pt); $ch=[WG]::GetWindow($main,5); while($ch -ne [IntPtr]::Zero){ if((ClassOf $ch) -eq 'Edit'){ $r=New-Object WG+RECT; [void][WG]::GetWindowRect($ch,[ref]$r); if([Math]::Abs(($r.L-$pt.X)-$cx) -le 2 -and [Math]::Abs(($r.T-$pt.Y)-$cy) -le 2){ return $ch } }; $ch=[WG]::GetWindow($ch,2) }; [IntPtr]::Zero }
function GetEditTxt($h){ $sb=New-Object Text.StringBuilder 256; [void][WG]::SendMessageStr($h,0x000D,[IntPtr]256,$sb); $sb.ToString() }
function AllDesc($root){ $res=New-Object System.Collections.ArrayList; $stack=New-Object System.Collections.Stack; $stack.Push($root); while($stack.Count -gt 0){ $h=[IntPtr]$stack.Pop(); $ch=[WG]::GetWindow($h,5); while($ch -ne [IntPtr]::Zero){ [void]$res.Add($ch); $stack.Push($ch); $ch=[WG]::GetWindow($ch,2) } }; return $res }
function FindDlg($procId,$title){ foreach($h in [WG]::Tops([uint32]$procId)){ if((ClassOf $h) -eq '#32770' -and (TxtOf $h) -eq $title){ return $h } }; [IntPtr]::Zero }
function AnyDlg($procId,$exclude){ foreach($h in [WG]::Tops([uint32]$procId)){ if((ClassOf $h) -eq '#32770' -and (TxtOf $h) -ne $exclude){ return $h } }; [IntPtr]::Zero }
function ClickBtn($dlg,$pattern){ foreach($b in @(AllDesc $dlg | Where-Object { (ClassOf $_) -eq 'Button' -and (TxtOf $_) -match $pattern })){ "  click-btn=[$(TxtOf $b)]"; [void][WG]::SendMessageW($b,0x00F5,[IntPtr]::Zero,[IntPtr]::Zero); return $true }; return $false }
function SetDlgEdit($dlg,$path){
  $eds=@(AllDesc $dlg | Where-Object { (ClassOf $_) -eq 'Edit' })
  $eds=@($eds | Sort-Object { if((ReadText $_).Length -gt 0){0}else{1} })
  foreach($e in $eds){ [void][WG]::SendMessageText($e,0x000C,[IntPtr]::Zero,$path); Start-Sleep -Milliseconds 150; if((ReadText $e) -eq $path){ return $true } }
  return $false
}

$target='G:\spf430-min\gd-e2e-saved.gd'
Remove-Item -LiteralPath $target -ErrorAction SilentlyContinue
$fail=@()
$p=Start-Process -FilePath 'G:\spf430-min\spf430.exe' -ArgumentList 'G:\spf430-min\lib\ext\gui-designer.f' -WorkingDirectory 'G:\spf430-min' -PassThru
Start-Sleep -Milliseconds 1500
$main=(Get-Process -Id $p.Id).MainWindowHandle
$canvas=FindCanvas $main
$ex=FindEdit $main 560 225; $ey=FindEdit $main 619 225; $ew=FindEdit $main 680 225; $eh=FindEdit $main 744 225
function ShowF($tag){ "$tag x=$(GetEditTxt $ex) y=$(GetEditTxt $ey) w=$(GetEditTxt $ew) h=$(GetEditTxt $eh)" }
function ExpectF($tag,$x,$y,$w,$h){ $line=ShowF $tag; $line; if($line -ne "$tag x=$x y=$y w=$w h=$h"){ $script:fail += "expect-$tag" } }
function LClick($x,$y){ [void][WG]::PostMessageW($canvas,0x0201,[IntPtr]1,(MakeL $x $y)); Start-Sleep -Milliseconds 150; [void][WG]::PostMessageW($canvas,0x0202,[IntPtr]0,(MakeL $x $y)); Start-Sleep -Milliseconds 350 }
function DragTo($x1,$y1,$x2,$y2){ [void][WG]::PostMessageW($canvas,0x0201,[IntPtr]1,(MakeL $x1 $y1)); Start-Sleep -Milliseconds 150; [void][WG]::PostMessageW($canvas,0x0200,[IntPtr]1,(MakeL $x2 $y2)); Start-Sleep -Milliseconds 150; [void][WG]::PostMessageW($canvas,0x0202,[IntPtr]0,(MakeL $x2 $y2)); Start-Sleep -Milliseconds 350 }

'--- overflow check'
$cr=New-Object WG+RECT; [void][WG]::GetClientRect($main,[ref]$cr)
$pt0=New-Object WG+POINT; $pt0.X=0; $pt0.Y=0; [void][WG]::ClientToScreen($main,[ref]$pt0)
$overflow=0
$ch=[WG]::GetWindow($main,5)
while($ch -ne [IntPtr]::Zero){
  $r=New-Object WG+RECT; [void][WG]::GetWindowRect($ch,[ref]$r)
  $l=$r.L-$pt0.X; $t=$r.T-$pt0.Y; $rr=$r.R-$pt0.X; $bb=$r.B-$pt0.Y
  if($l -lt 0 -or $t -lt 0 -or $rr -gt $cr.R -or $bb -gt $cr.B){ $overflow++; "  overflow: class=[$(ClassOf $ch)] text=[$(TxtOf $ch)] rect=$l,$t-$rr,$bb client=$($cr.R)x$($cr.B)" }
  $ch=[WG]::GetWindow($ch,2)
}
"overflow=$overflow"
if($overflow -ne 0){ $fail += 'overflow' }

'--- create (RMB)'
[void][WG]::PostMessageW($canvas,0x0204,[IntPtr]2,(MakeL 150 150)); Start-Sleep -Milliseconds 400
ExpectF 'after-place' 90 139 120 22

'--- drag'
DragTo 150 150 180 170
ExpectF 'after-drag' 120 159 120 22

'--- resize'
DragTo 238 170 268 170
ExpectF 'after-resize' 120 159 150 22

'--- save .gd'
$btnSave=FindChildByText $main 'Сохранить .gd'
if($btnSave -eq [IntPtr]::Zero){ $fail += 'no-savegd-btn'; 'no-savegd-btn' }
else {
  [void][WG]::SendMessageW($btnSave,0x00F5,[IntPtr]::Zero,[IntPtr]::Zero)
  [void][WG]::PostMessageW($main,0,[IntPtr]::Zero,[IntPtr]::Zero)
  Start-Sleep -Milliseconds 900
  $dlg=AnyDlg $p.Id 'Подтверждение'
  "save-dlg=$dlg title=[$(TxtOf $dlg)]"
  if($dlg -eq [IntPtr]::Zero){ $fail += 'no-save-dlg' }
  else {
    $set=SetDlgEdit $dlg $target
    "save-edit-set=$set"
    if(-not $set){ $fail += 'save-edit' }
    $clicked=ClickBtn $dlg 'хранить'
    if(-not $clicked){ $fail += 'no-save-btn' }
    Start-Sleep -Milliseconds 1300
  }
}
"file-exists=$(Test-Path -LiteralPath $target)"
if(-not (Test-Path -LiteralPath $target)){ $fail += 'no-file' }
else {
  $lines=Get-Content -LiteralPath $target -Encoding UTF8
  "gd-lines=$($lines.Count) first=[$($lines[0])] form=[$($lines[1])]"
  if($lines[0] -ne 'GD 3'){ $fail += 'gd-header' }
  if($lines[1] -ne 'FORM "Моя форма" 660 620'){ $fail += 'gd-form-line' }
  if(($lines | Select-String -SimpleMatch 'TEXT "Текст" c1 120 159 150 22').Count -ne 1){ $fail += 'gd-comp-line'; ($lines | Out-String) }
}

'--- dirty move'
DragTo 195 170 225 190
ExpectF 'after-move2' 150 179 150 22

'--- open .gd (open dialog first, then dirty confirm)'
$btnOpen=FindChildByText $main 'Открыть .gd'
if($btnOpen -eq [IntPtr]::Zero){ $fail += 'no-opengd-btn'; 'no-opengd-btn' }
else {
  [void][WG]::SendMessageW($btnOpen,0x00F5,[IntPtr]::Zero,[IntPtr]::Zero)
  [void][WG]::PostMessageW($main,0,[IntPtr]::Zero,[IntPtr]::Zero)
  $odlg=[IntPtr]::Zero
  for($i=0;$i -lt 40 -and $odlg -eq [IntPtr]::Zero;$i++){ Start-Sleep -Milliseconds 100; $odlg=AnyDlg $p.Id '' }
  "open-dlg=$odlg title=[$(TxtOf $odlg)]"
  if($odlg -eq [IntPtr]::Zero){ $fail += 'no-open-dlg' }
  else {
    $set=SetDlgEdit $odlg $target
    "open-edit-set=$set"
    if(-not $set){ $fail += 'open-edit' }
    if(-not (ClickBtn $odlg 'ткрыть')){ $fail += 'no-open-btn' }
    $conf=[IntPtr]::Zero
    for($i=0;$i -lt 40 -and $conf -eq [IntPtr]::Zero;$i++){ Start-Sleep -Milliseconds 100; $conf=FindDlg $p.Id 'Подтверждение' }
    "confirm-dlg=$conf"
    if($conf -eq [IntPtr]::Zero){ $fail += 'no-confirm' }
    else {
      if(-not (ClickBtn $conf '^&?Да$')){ $fail += 'no-yes-btn' }
      Start-Sleep -Milliseconds 1400
    }
  }
}
$title=TxtOf $main
"title-after-open=[$title]"
if($title -ne 'GUI-дизайнер форм — gd-e2e-saved.gd'){ $fail += 'title' }
$found=0
foreach($s in @(AllDesc $main | Where-Object { (ClassOf $_) -eq 'Static' })){ if((ReadText $s) -eq 'Проект открыт'){ $found++ } }
"status-open=$found"
if($found -lt 1){ $fail += 'status-open' }

'--- select restored component'
LClick 195 170
ExpectF 'after-open' 120 159 150 22

if(-not $p.HasExited){ Stop-Process -Id $p.Id -Force }
Remove-Item -LiteralPath $target -ErrorAction SilentlyContinue
if($fail.Count -eq 0){ 'E2E_GD_OK' } else { 'E2E_GD_FAIL: ' + ($fail -join ',') }
