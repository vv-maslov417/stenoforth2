@echo off
rem SP-Forth REPL: launch spf486, type INCLUDED for the file, keep the session alive
rem usage: run-spf-repl.cmd "file.f"
if "%~1"=="" (
  echo usage: run-spf-repl.cmd "file.f"
  exit /b 2
)
"F:\spf429\devel\~stenoforth2-1\bin\spf-repl.exe" "%~1"
exit /b %errorlevel%
