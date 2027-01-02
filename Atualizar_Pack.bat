@echo off
title Atualizador 1-Clique - L4D2 Multislots Pack
echo ====================================================================
echo   Atualizador Automatico - L4D2 Multislots Pack (GitHub -> Local)
echo ====================================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\update_pack.ps1"
echo.
pause
