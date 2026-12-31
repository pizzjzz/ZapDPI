@echo off
setlocal
title C0RDPI - Reinstall Darwin SDK from Xcode.xip

rem WSL distro where xtool and ~/ZapDPI are installed.
set WSL_DISTRO=Ubuntu

echo ==================================================
echo   C0RDPI - Darwin SDK setup for xtool
echo   1) Download FULL Xcode 27.1 .xip from
echo      https://developer.apple.com/download/all/?q=Xcode
echo   2) Put it in your Windows Downloads folder
echo   3) This script will verify and install it
echo ==================================================
echo.

wsl -d %WSL_DISTRO% bash -lc "cd ~/ZapDPI && (git pull --ff-only || true) && bash scripts/install-sdk.sh"

echo.
pause
