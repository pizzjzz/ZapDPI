@echo off
setlocal
title C0RDPI VPN IPA Build (xtool / WSL)

rem WSL distro where xtool and ~/ZapDPI are installed.
set WSL_DISTRO=Ubuntu

echo ==================================================
echo   C0RDPI - build VPN IPA with Network Extension
echo   Distro: %WSL_DISTRO%
echo   Output: dist\C0RDPI-vpn-unsigned.ipa
echo ==================================================
echo.

wsl -d %WSL_DISTRO% bash -lc "if [ ! -d ~/ZapDPI/.git ]; then echo [setup] Cloning ZapDPI...; git clone https://github.com/pizzjzz/ZapDPI.git ~/ZapDPI || exit 1; fi; cd ~/ZapDPI && (git pull --ff-only || true) && bash scripts/build-vpn-ipa.sh"

echo.
echo ==================================================
echo   Finished. Check dist\C0RDPI-vpn-unsigned.ipa
echo ==================================================
pause
