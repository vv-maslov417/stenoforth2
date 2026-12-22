$root='G:\spf430-min'
$spf=Join-Path $root 'spf430.exe'
$fail=New-Object System.Collections.ArrayList
$log=New-Object System.Collections.ArrayList

function RunExe($fname,$outName,$timeoutMs){
  $p=Start-Process -FilePath $spf -ArgumentList (Join-Path $root $fname) -WorkingDirectory $root -RedirectStandardOutput (Join-Path $root $outName) -RedirectStandardError (Join-Path $root ($outName+'.err')) -PassThru -WindowStyle Hidden
  if(-not $p.WaitForExit($timeoutMs)){ $p.Kill(); return '' }
  return [IO.File]::ReadAllText((Join-Path $root $outName),[Text.Encoding]::UTF8)
}
function RunPs1($fname,$outName,$timeoutMs){
  $ps=Join-Path $root $fname
  $out=Join-Path $root $outName
  $p=Start-Process -FilePath 'powershell' -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$ps -WorkingDirectory $root -RedirectStandardOutput $out -RedirectStandardError ($out+'.err') -PassThru -WindowStyle Hidden
  if(-not $p.WaitForExit($timeoutMs)){ $p.Kill(); return '' }
  return [IO.File]::ReadAllText($out,[Text.Encoding]::UTF8)
}
function Chk($name,$ok){
  if($ok){ [void]$log.Add("OK   $name") }
  else { [void]$log.Add("FAIL $name"); [void]$fail.Add($name) }
}

$t=RunExe 'gd-test-load.f' 'gd-test-load.out' 60000
Chk 'selftest' ($t -match 'SELFTEST_GD_OK')

$refs=Get-ChildItem (Join-Path $root 'gd-ref\designer-selftest-*') | Where-Object { $_.Extension -eq '.f' -or $_.Extension -eq '.gd' }
$rbad=0
foreach($r in $refs){
  $cur=Join-Path $root $r.Name
  if(-not (Test-Path -LiteralPath $cur)){ $rbad++; [void]$log.Add("REF-MISSING $($r.Name)"); continue }
  if((Get-FileHash -LiteralPath $cur -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $r.FullName -Algorithm SHA256).Hash){ $rbad++; [void]$log.Add("REF-DIFF $($r.Name)") }
}
Chk "ref-files($($refs.Count))" ($rbad -eq 0)

$t=RunExe 'gd-compat-test.f' 'gd-compat-test.out' 60000
Chk 'compat' ($t -match 'COMPAT_OK')

$t=RunPs1 'gd-helptest.ps1' 'gd-helptest.log' 90000
Chk 'helptest' ($t -match 'HELP_GUI_OK')

$t=RunPs1 'gd-realtest4.ps1' 'gd-realtest4.log' 90000
Chk 'realtest4' ($t -match 'after-resize x=120 y=159 w=150 h=22')

$t=RunPs1 'gd-e2e-gd.ps1' 'gd-e2e-gd.log' 150000
Chk 'e2e-gd' ($t -match 'E2E_GD_OK')

foreach($l in $log){ $l }
if($fail.Count -eq 0){ 'REGRESS_OK' } else { 'REGRESS_FAIL: ' + ($fail -join ',') }
