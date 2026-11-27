@echo off
rem SP-Forth 4.29: transcribe file with spf486.exe (console codepage unchanged)
rem usage: run-spf.cmd "file.f"
if "%~1"=="" (
  echo usage: run-spf.cmd "file.f"
  exit /b 2
)
"F:\spf429\devel\~stenoforth2-1\bin\spf486.exe" "%~1"
exit /b %errorlevel%
