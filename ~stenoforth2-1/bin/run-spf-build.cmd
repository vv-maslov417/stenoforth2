@echo off
rem Build spf4290.f with spf4p.exe of F:\spf429. Build only - no system start.
rem Modes (2nd arg):
rem   noopen  - build only, no pause (for automation)
rem   (any)   - build, show summary, wait for a key press
setlocal
set LOG=%~dp0build.log
echo === start %DATE% %TIME% arg=[%~1] mode=[%~2] ===> "%LOG%"
if "%~1"=="" (
  echo usage: run-spf-build.cmd "file.f" [noopen]
  echo ERROR: no argument >> "%LOG%"
  exit /b 2
)
if not exist "%~f1" (
  echo ERROR: file not found: %~f1
  echo ERROR: file not found: %~f1 >> "%LOG%"
  exit /b 3
)
echo === build: %~nx1 ===
echo === build: %~nx1 === >> "%LOG%"
pushd F:\spf429
"F:\spf429\spf4p.exe" < "%~f1" >> "%LOG%" 2>&1
set RC=%errorlevel%
popd
echo === exit=%RC% ===
echo === exit=%RC% === >> "%LOG%"
if exist "%~dp0spf486.exe" for %%F in ("%~dp0spf486.exe") do (
  echo === spf486.exe %%~zF bytes, %%~tF ===
  echo === spf486.exe %%~zF bytes, %%~tF === >> "%LOG%"
)
if /i "%~2"=="noopen" exit /b %RC%
echo.
pause
exit /b %RC%