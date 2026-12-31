@echo off
setlocal
title C0RDPI Build (xtool / WSL)

rem WSL distro where xtool and ~/ZapDPI are installed.
rem Run "wsl -l -q" in PowerShell to list distros and change this if needed.
set WSL_DISTRO=Ubuntu

echo ==================================================
echo   C0RDPI - one-click xtool build
echo   Distro: %WSL_DISTRO%
echo   WSL: update repo and open build menu
echo ==================================================
echo.

wsl -d %WSL_DISTRO% bash -lc "if [ ! -d ~/ZapDPI/.git ]; then echo [setup] Cloning ZapDPI...; git clone https://github.com/pizzjzz/ZapDPI.git ~/ZapDPI || exit 1; fi; cd ~/ZapDPI && (git pull --ff-only || true) && bash build.sh"

echo.
echo ==================================================
echo   Finished. You can close this window.
echo ==================================================
pause
