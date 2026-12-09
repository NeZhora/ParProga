@echo off
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\..\run_local.ps1" -Source "%~dp0mpi_harmonic.c" %*
exit /b %errorlevel%
