@echo off
chcp 65001 >nul
title nnnbbbbplus Antigravity BreakArmor v4.5 - Uninstall
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Uninstall.ps1" -Force
pause
