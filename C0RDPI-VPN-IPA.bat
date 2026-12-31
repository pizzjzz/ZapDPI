@echo off
setlocal
title C0RDPI VPN IPA Build (xtool / WSL)

rem WSL distro where xtool and ~/ZapDPI are installed.
set WSL_DISTRO=Ubuntu

echo ==================================================
echo   C0RDPI - build VPN IPA with Network Extension
echo   Output (on success): dist\C0RDPI-vpn-unsigned.ipa
echo ==================================================
echo.

wsl -d %WSL_DISTRO% bash -lc "if [ ! -d ~/ZapDPI/.git ]; then echo [setup] Cloning ZapDPI...; git clone https://github.com/pizzjzz/ZapDPI.git ~/ZapDPI || exit 1; fi; cd ~/ZapDPI && (git pull --ff-only || true) && bash scripts/build-vpn-ipa.sh"
set RC=%ERRORLEVEL%

echo.
if "%RC%"=="0" (
  echo ==================================================
  echo   OK: dist\C0RDPI-vpn-unsigned.ipa
  echo ==================================================
) else (
  echo ==================================================
  echo   LOCAL BUILD FAILED ^(code %RC%^)
  echo.
  echo   Common cause: incompatible Darwin SDK 27.2 in WSL.
  echo   The cloud build already produces the IPA - opening
  echo   GitHub Actions runs in your browser...
  echo ==================================================
  start "" "https://github.com/pizzjzz/ZapDPI/actions/workflows/build.yml"
)
echo.
pause
