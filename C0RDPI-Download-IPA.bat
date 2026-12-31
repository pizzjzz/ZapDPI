@echo off
title C0RDPI - Download built IPA (GitHub Actions)
echo Otkryvayu stranicu s sobrannymi IPA...
echo.
echo 1) Otkroyte posledniy USPESHNIY zapusk (zelyonaya galochka)
echo 2) Prolistayte vniz do sekcii "Artifacts"
echo 3) Skachayte C0RDPI-proxy-ipa  ili  C0RDPI-vpn-ipa
echo    (GitHub otdaet ih kak .zip - raspakuyte, vnutri .ipa)
echo.
start "" "https://github.com/pizzjzz/ZapDPI/actions/workflows/build.yml?query=branch:main"
pause
