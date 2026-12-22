Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class WE {
 [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint c);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr SendMessageStr(IntPtr h, uint m, IntPtr w, StringBuilder l);
 [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
 [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
 public struct RECT { public int L,T,R,B; }
 public struct POINT { public int X,Y; }
}
"@
function MakeL($x,$y){ [IntPtr](($x -band 0xFFFF) -bor (($y -band 0xFFFF) -shl 16)) }
function ClassOf($h){ $sb=New-Object Text.StringBuilder 64; [void][WE]::GetClassNameW($h,$sb,64); $sb.ToString() }
function FindCanvas($main){ $ch=[WE]::GetWindow($main,5); while($ch -ne [IntPtr]::Zero){ if((ClassOf $ch) -eq 'GdCanvas'){ return $ch }; $ch=[WE]::GetWindow($ch,2) }; [IntPtr]::Zero }
function FindEdit($main,$cx,$cy){ $pt=New-Object WE+POINT; [void][WE]::ClientToScreen($main,[ref]$pt); $ch=[WE]::GetWindow($main,5); while($ch -ne [IntPtr]::Zero){ if((ClassOf $ch) -eq 'Edit'){ $r=New-Object WE+RECT; [void][WE]::GetWindowRect($ch,[ref]$r); if([Math]::Abs(($r.L-$pt.X)-$cx) -le 2 -and [Math]::Abs(($r.T-$pt.Y)-$cy) -le 2){ return $ch } }; $ch=[WE]::GetWindow($ch,2) }; [IntPtr]::Zero }
function GetEditTxt($h){ $sb=New-Object Text.StringBuilder 256; [void][WE]::SendMessageStr($h,0x000D,[IntPtr]256,$sb); $sb.ToString() }
$p=Start-Process -FilePath 'G:\spf430-min\spf430.exe' -ArgumentList 'G:\spf430-min\lib\ext\gui-designer.f' -WorkingDirectory 'G:\spf430-min' -PassThru
Start-Sleep -Milliseconds 1500
$main=(Get-Process -Id $p.Id).MainWindowHandle; $canvas=FindCanvas $main
$ex=FindEdit $main 560 225; $ey=FindEdit $main 619 225; $ew=FindEdit $main 680 225; $eh=FindEdit $main 744 225
function ShowF($tag){ "$tag x=$(GetEditTxt $ex) y=$(GetEditTxt $ey) w=$(GetEditTxt $ew) h=$(GetEditTxt $eh)" }
[void][WE]::PostMessageW($canvas,0x0204,[IntPtr]2,(MakeL 150 150)); Start-Sleep -Milliseconds 350
ShowF 'after-place'
[void][WE]::PostMessageW($canvas,0x0201,[IntPtr]1,(MakeL 150 150)); Start-Sleep -Milliseconds 150
[void][WE]::PostMessageW($canvas,0x0200,[IntPtr]1,(MakeL 180 170)); Start-Sleep -Milliseconds 150
[void][WE]::PostMessageW($canvas,0x0202,[IntPtr]0,(MakeL 180 170)); Start-Sleep -Milliseconds 350
ShowF 'after-drag '
[void][WE]::PostMessageW($canvas,0x0201,[IntPtr]1,(MakeL 238 170)); Start-Sleep -Milliseconds 150
[void][WE]::PostMessageW($canvas,0x0200,[IntPtr]1,(MakeL 268 170)); Start-Sleep -Milliseconds 150
[void][WE]::PostMessageW($canvas,0x0202,[IntPtr]0,(MakeL 268 170)); Start-Sleep -Milliseconds 350
ShowF 'after-resize'
if(-not $p.HasExited){ Stop-Process -Id $p.Id -Force }
