@echo off
rem Forth source -> HTML + PNG next to the source file (for Telegram etc.)
rem usage: forth-shot.cmd "file.f"
if "%~1"=="" (
  echo usage: forth-shot.cmd "file.f"
  exit /b 2
)
powershell -NoProfile -ExecutionPolicy Bypass -File "F:\spf429\devel\~stenoforth2-1\bin\forth-to-html.ps1" -Path "%~1" -Png "%~dpn1.png"
exit /b %errorlevel%
