#!/usr/bin/env bash
#
# Переустановка Darwin Swift SDK для xtool из Xcode.xip.
#
# Зачем: SDK от Xcode 27.2 не собирает Darwin-модуль под Swift 6.4.2
# (ошибки "missing '#include <sys/_types/_u_char.h>'"). Документация
# xtool 1.27 рекомендует Xcode 27.1.
#
# Использование:
#   bash scripts/install-sdk.sh [путь/к/Xcode.xip] [--force]
#
# Без аргументов скрипт ищет самый свежий Xcode*.xip в Downloads
# пользователя Windows и в ~/Downloads WSL.

set -euo pipefail

for _d in /usr/share/swift/usr/bin /usr/local/swift/usr/bin "$HOME/swift/usr/bin"; do
    [ -d "$_d" ] && PATH="$_d:$PATH"
done
export PATH

FORCE=0
XIP=""
for arg in "$@"; do
    case "$arg" in
        --force) FORCE=1 ;;
        *) XIP="$arg" ;;
    esac
done

if [ -z "$XIP" ]; then
    XIP="$(
        {
            ls -t /mnt/c/Users/*/Downloads/Xcode*.xip 2>/dev/null || true
            ls -t "$HOME"/Downloads/Xcode*.xip "$HOME"/Xcode*.xip 2>/dev/null || true
        } | head -1
    )"
fi

if [ -z "$XIP" ] || [ ! -f "$XIP" ]; then
    echo "Xcode.xip не найден."
    echo "Скачайте ПОЛНЫЙ Xcode 27.1 (.xip) в браузере после входа в Apple ID:"
    echo "  https://developer.apple.com/download/all/?q=Xcode"
    echo "и положите в C:\\Users\\<вы>\\Downloads, затем запустите скрипт снова."
    exit 1
fi

echo "==> Использую: $XIP"
ls -lh "$XIP"

# Проверка, что xip (xar) не обрезан при скачивании.
if command -v python3 >/dev/null 2>&1 && [ "$FORCE" != "1" ]; then
    python3 - "$XIP" <<'PY'
import struct, zlib, sys, os, re
p = sys.argv[1]
size = os.path.getsize(p)
with open(p, "rb") as f:
    if f.read(4) != b"xar!":
        print("Файл не является xar/xip архивом.")
        sys.exit(2)
    hdr = f.read(24)
    hsize = struct.unpack(">H", hdr[0:2])[0]
    toc_c, toc_u = struct.unpack(">QQ", hdr[4:20])
    f.seek(hsize)
    toc = zlib.decompress(f.read(toc_c)).decode("utf-8", "replace")
blocks = re.findall(r"<data>.*?<offset>(\d+)</offset>.*?<length>(\d+)</length>.*?</data>", toc, re.S)
end = max([hsize + toc_c + int(o) + int(l) for o, l in blocks], default=0)
print(f"    размер файла: {size/1e9:.2f} ГБ, по архиву должно быть: {end/1e9:.2f} ГБ")
if end > size + 1_000_000:
    print("ОШИБКА: архив недокачан (TRUNCATED). Докачайте Xcode.xip или скачайте заново.")
    print("Если уверены, что файл целый, запустите с --force.")
    sys.exit(3)
print("    целостность xar-таблицы: OK")
PY
fi

echo "==> Текущий SDK:"
xtool sdk status 2>&1 | head -6 || true

echo "==> Удаляю старый Darwin SDK..."
xtool sdk remove || true

echo "==> Устанавливаю SDK из Xcode.xip (это долго: распаковка ~10 ГБ)..."
xtool sdk install "$XIP"

echo "==> Готово. Статус:"
xtool sdk status

echo
echo "Теперь соберите приложение:"
echo "  bash build.sh app     # или двойной клик C0RDPI-build.bat -> пункт 2"
