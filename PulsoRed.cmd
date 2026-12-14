@echo off
setlocal
title PulsoRed
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0PulsoRed.ps1"
if errorlevel 1 pause
