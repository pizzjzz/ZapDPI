#!/usr/bin/env bash
#
# C0RDPI — единый скрипт сборки через xtool.
#
# Запуск:
#   bash build.sh                # интерактивное меню
#   bash build.sh dev            # собрать, установить и запустить на iPhone (xtool dev)
#   bash build.sh app            # только собрать C0RDPI.app (xtool dev build)
#   bash build.sh ipa            # собрать VPN IPA с C0RDPITunnel.appex
#   bash build.sh update         # git pull
#   bash build.sh clean          # очистить кэш и собрать .app заново
#
# Скрипт работает в WSL/Linux, где установлен xtool.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Swift toolchain часто добавляется в PATH только интерактивным ~/.bashrc
# (например, /usr/share/swift/usr/bin). Из лаунчера (.bat -> bash -lc)
# оболочка неинтерактивна, поэтому подстраховываемся сами.
for _swiftDir in /usr/share/swift/usr/bin /usr/local/swift/usr/bin "$HOME/swift/usr/bin" "$HOME/.local/share/swift/usr/bin"; do
    if [ -d "$_swiftDir" ]; then
        PATH="$_swiftDir:$PATH"
    fi
done
export PATH

# ---------- оформление ----------

if [ -t 1 ]; then
    C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'
    C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_CYAN=$'\033[36m'
else
    C_RESET=""; C_BOLD=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_CYAN=""
fi

info() { echo "${C_CYAN}==>${C_RESET} $*"; }
ok()   { echo "${C_GREEN}OK:${C_RESET} $*"; }
warn() { echo "${C_YELLOW}Внимание:${C_RESET} $*"; }
err()  { echo "${C_RED}Ошибка:${C_RESET} $*" >&2; }

# ---------- проверки ----------

require_xtool() {
    if ! command -v xtool >/dev/null 2>&1; then
        err "xtool не найден в PATH."
        cat <<'EOF'

Установите xtool (в WSL):
  curl -fL "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" -o xtool
  chmod +x xtool
  sudo mv xtool /usr/local/bin/xtool
  xtool setup

После этого запустите скрипт снова.
EOF
        exit 1
    fi
}

ensure_deps() {
    info "Проверка локальных зависимостей..."
    bash "$ROOT/scripts/setup-deps.sh"
}

# VPN-скрипт временно подменяет xtool.yml и возвращает его через trap.
# Если прошлый запуск был убит — здесь восстанавливаем обычный конфиг.
restore_xtool_config() {
    if [ -f xtool.yml.bak ]; then
        warn "Найден xtool.yml.bak — восстанавливаю xtool.yml"
        mv -f xtool.yml.bak xtool.yml
    fi

    if [ -f xtool.yml ] && grep -q "C0RDPITunnel" xtool.yml 2>/dev/null; then
        if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
            warn "xtool.yml содержит VPN-конфиг — возвращаю обычный из git"
            git checkout -- xtool.yml 2>/dev/null || true
        fi
    fi
}

pull_latest() {
    info "Обновление репозитория (git pull --ff-only)..."
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git pull --ff-only || warn "Не удалось обновиться автоматически (возможны локальные изменения). Продолжаю с текущей версией."
    else
        warn "Каталог не является git-репозиторием — пропускаю обновление."
    fi
}

build_dev() {
    ensure_deps
    restore_xtool_config
    info "Сборка, установка и запуск на устройстве: xtool dev"
    xtool dev
}

build_app() {
    ensure_deps
    restore_xtool_config
    info "Сборка приложения без установки: xtool dev build"
    xtool dev build
    echo
    ok "Готовый бандл: $ROOT/xtool/C0RDPI.app"
}

build_ipa() {
    ensure_deps
    info "Сборка VPN IPA (с Network Extension)"
    bash "$ROOT/scripts/build-vpn-ipa.sh"
}

clean_and_build() {
    ensure_deps
    restore_xtool_config
    info "Очистка .build, xtool, Package.resolved..."
    rm -rf .build xtool Package.resolved
    info "Полная пересборка (xtool dev build)..."
    xtool dev build
    echo
    ok "Готово: $ROOT/xtool/C0RDPI.app"
}

# ---------- меню ----------

show_menu() {
    local version
    version="$(xtool --version 2>/dev/null | head -n1 || echo 'не определена')"

    echo
    echo "${C_BOLD}${C_CYAN}  C0RDPI — сборка через xtool${C_RESET}"
    echo "  Каталог: $ROOT"
    echo "  xtool:   $version"
    echo "  Git:     $(git rev-parse --short HEAD 2>/dev/null || echo '—')"
    echo
    echo "  ${C_BOLD}1${C_RESET}) Обновить код и собрать + установить на iPhone  ${C_GREEN}[рекомендуется]${C_RESET}"
    echo "  ${C_BOLD}2${C_RESET}) Только собрать C0RDPI.app (без установки)"
    echo "  ${C_BOLD}3${C_RESET}) Собрать IPA с VPN-расширением (для сторонней подписи)"
    echo "  ${C_BOLD}4${C_RESET}) Обновить код из GitHub (git pull)"
    echo "  ${C_BOLD}5${C_RESET}) Очистить кэш и полностью пересобрать .app"
    echo "  ${C_BOLD}0${C_RESET}) Выход"
    echo
}

pause() {
    echo
    read -r -p "Нажмите Enter, чтобы вернуться в меню..." _ || true
}

interactive() {
    while true; do
        show_menu
        local choice
        read -r -p "Выбор [1]: " choice || true
        choice="${choice:-1}"

        case "$choice" in
            1) pull_latest; build_dev; pause ;;
            2) build_app; pause ;;
            3) pull_latest; build_ipa; pause ;;
            4) pull_latest; pause ;;
            5) clean_and_build; pause ;;
            0|q|Q) echo "Пока."; exit 0 ;;
            *) warn "Неизвестный выбор: $choice"; sleep 1 ;;
        esac
    done
}

# ---------- вход ----------

require_xtool

case "${1:-menu}" in
    menu|"") interactive ;;
    dev|run|install) pull_latest; build_dev ;;
    app|build) build_app ;;
    ipa|vpn) build_ipa ;;
    update|pull) pull_latest ;;
    clean) clean_and_build ;;
    *)
        err "Неизвестный режим: $1"
        echo "Доступно: dev | app | ipa | update | clean | menu"
        exit 2
        ;;
esac
