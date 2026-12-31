#!/usr/bin/env bash
#
# Готовит локальные зависимости C0RDPI.
#
# SwByeDPI клонируется в Vendor/SwByeDPI на конкретный коммит и подключается
# в Package.swift как path-пакет. Это обходит баг xtool 1.24.x с branch-
# зависимостями (отсутствие Package.resolved во временном пакете сборки).
#
# Запускается автоматически из build.sh / build-vpn-ipa.sh.
# Можно выполнить вручную: bash scripts/setup-deps.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/Vendor/SwByeDPI"

# master на момент разработки (соответствует тегу 0.17.3+1).
SWBYEDPI_REV="dd46b1c952f6695070c596b41a6b63a70dcacf74"
SWBYEDPI_URL="https://github.com/mIwr/SwByeDPI.git"

if [ -f "$DEST/Package.swift" ]; then
    CURRENT="$(git -C "$DEST" rev-parse HEAD 2>/dev/null || true)"
    if [ "$CURRENT" = "$SWBYEDPI_REV" ]; then
        echo "==> SwByeDPI уже на закреплённом коммите ${SWBYEDPI_REV:0:12}"
    else
        echo "==> SwByeDPI: переключаю $CURRENT -> ${SWBYEDPI_REV:0:12}"
        git -C "$DEST" fetch --depth 1 origin "$SWBYEDPI_REV"
        git -C "$DEST" checkout --detach "$SWBYEDPI_REV"
    fi
else
    echo "==> Клонирую SwByeDPI в Vendor/SwByeDPI..."
    mkdir -p "$ROOT/Vendor"
    rm -rf "$DEST"
    git clone "$SWBYEDPI_URL" "$DEST"
    git -C "$DEST" checkout --detach "$SWBYEDPI_REV"
fi

# Старый Package.resolved мог содержать remote-привязку SwByeDPI по ветке.
# После перехода на path-пакет пины должны пересчитаться заново.
if [ -f "$ROOT/Package.resolved" ] && grep -q "mIwr/SwByeDPI" "$ROOT/Package.resolved"; then
    echo "==> Удаляю устаревший Package.resolved (remote SwByeDPI)"
    rm -f "$ROOT/Package.resolved"
fi

echo "==> Зависимости готовы."
