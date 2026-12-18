@echo off
rem SP-Forth 4.29: transcribe file with spf486.exe in UTF-8 console (chcp 65001)
rem usage: run-spf-utf8.cmd "file.f"
if "%~1"=="" (
  echo usage: run-spf-utf8.cmd "file.f"
  exit /b 2
)
chcp 65001 >nul
"F:\spf429\devel\~stenoforth2-1\bin\spf486.exe" "%~1"
exit /b %errorlevel%
