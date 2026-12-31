#!/usr/bin/env bash
#
# Собирает C0RDPI с Network Extension (C0RDPITunnel.appex) и упаковывает
# IPA, готовый к сторонней подписи (Signulous / rcodesign / ваш сервис).
#
# Запуск в WSL/Linux:
#   bash scripts/build-vpn-ipa.sh
#
# На выходе: dist/C0RDPI-vpn-unsigned.ipa
#
# ВАЖНО: это НЕ установка на iPhone. xtool dev build здесь используется только
# для компиляции и упаковки .app; подпись выполняет внешний сервис/инструмент.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# См. xtool-build.sh: Swift может быть только в интерактивном PATH.
for _swiftDir in /usr/share/swift/usr/bin /usr/local/swift/usr/bin "$HOME/swift/usr/bin" "$HOME/.local/share/swift/usr/bin"; do
    if [ -d "$_swiftDir" ]; then
        PATH="$_swiftDir:$PATH"
    fi
done
export PATH

if ! command -v xtool >/dev/null 2>&1; then
  echo "Ошибка: xtool не найден в PATH. Установите xtool и выполните 'xtool setup'." >&2
  exit 1
fi

if [ ! -f Package.swift ]; then
  echo "Ошибка: Package.swift не найден в $ROOT" >&2
  exit 1
fi

echo "==> Подготовка зависимостей (Vendor/SwByeDPI)"
bash "$ROOT/scripts/setup-deps.sh"

BACKUP="xtool.yml.bak"
cp xtool.yml "$BACKUP"

restore() {
  if [ -f "$BACKUP" ]; then
    mv -f "$BACKUP" xtool.yml
  fi
}
trap restore EXIT

echo "==> Включаю VPN-конфигурацию (xtool.vpn.yml -> xtool.yml)"
cp xtool.vpn.yml xtool.yml

echo "==> Сборка через xtool dev build"
xtool dev build

APP="xtool/C0RDPI.app"
if [ ! -d "$APP" ]; then
  echo "Ошибка: $APP не найден после сборки." >&2
  exit 1
fi

echo "==> Проверяю вложенное расширение"
if [ ! -d "$APP/PlugIns/C0RDPITunnel.appex" ]; then
  echo "Ошибка: PlugIns/C0RDPITunnel.appex отсутствует в $APP." >&2
  echo "Проверьте, что xtool.vpn.yml и таргет C0RDPITunnel собраны." >&2
  exit 1
fi

echo "==> Упаковка IPA"
rm -rf Payload dist
mkdir -p Payload dist
cp -R "$APP" "Payload/C0RDPI.app"

IPA="dist/C0RDPI-vpn-unsigned.ipa"
rm -f "$IPA"
zip -qr "$IPA" Payload
rm -rf Payload

echo ""
echo "Готово: $ROOT/$IPA"
echo "Дальше:"
echo "  1) Загрузите IPA в сервис подписи или подпишите rcodesign своими профилями."
echo "  2) Убедитесь, что сервис подписывает PlugIns/C0RDPITunnel.appex"
echo "     и сохраняет entitlement packet-tunnel-provider."
echo "  3) Установите подписанный IPA через сервис или ideviceinstaller."
