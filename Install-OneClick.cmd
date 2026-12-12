@echo off
chcp 65001 >nul
title nnnbbbbplus Antigravity BreakArmor v4.5 - OneClick Install
echo ====================================================
echo  Antigravity nnnbbbbplus BreakArmor v4.5 - OneClick Setup
echo ====================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-AntiGravity.ps1" -Force -AutoRestart
if %errorlevel% equ 0 (
    echo.
    echo  [OK] Install finished. Check green badge in Antigravity!
) else (
    echo.
    echo  [FAIL] Install exited with code %errorlevel%.
)
pause
