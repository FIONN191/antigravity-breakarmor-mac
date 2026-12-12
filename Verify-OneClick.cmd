@echo off
chcp 65001 >nul
title nnnbbbbplus Antigravity BreakArmor v4.5 - Verify
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0verify-install.ps1"
pause
