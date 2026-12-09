@echo off
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\..\run_local.ps1" -Source "%~dp0pthread_sequential.c"
exit /b %errorlevel%
