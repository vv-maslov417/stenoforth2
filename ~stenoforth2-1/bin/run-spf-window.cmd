@echo off
rem SP-Forth 4.29: transcribe file in a separate console window
rem usage: run-spf-window.cmd "file.f"
if "%~1"=="" (
  echo usage: run-spf-window.cmd "file.f"
  exit /b 2
)
start "SP-Forth" cmd /k ""F:\spf429\devel\~stenoforth2-1\bin\run-spf.cmd" "%~1""
exit /b 0
