@echo off
rem SP-Forth 4.29: load the file via INCLUDED, print the listing, exit
rem usage: run-spf-load.cmd "file.f"
if "%~1"=="" (
  echo usage: run-spf-load.cmd "file.f"
  exit /b 2
)
chcp 65001 >nul
echo S" %~f1" INCLUDED BYE | "F:\spf429\devel\~stenoforth2-1\bin\spf486.exe"
exit /b %errorlevel%
