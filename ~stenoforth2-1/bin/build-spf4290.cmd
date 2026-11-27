@echo off
rem Build spf4290.f in a separate console window (build only, no system start).
rem No quotes anywhere: paths contain no spaces.
start "SP-Forth build" cmd /k %~dp0run-spf-build.cmd %~dp0..\spf4290.f console
exit /b 0