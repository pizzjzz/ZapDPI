# C0RDPI — iOS-клиент обхода DPI на ядре ByeDPI

**C0RDPI** — приложение для iPhone, которое обходит DPI-блокировки с помощью
нативного ядра [**ByeDPI**](https://github.com/hufrea/byedpi), обёрнутого в
Swift-библиотеку [**SwByeDPI**](https://github.com/mIwr/SwByeDPI).

Никаких собственных серверов и VPS: SOCKS5-прокси с модификацией трафика
поднимается **прямо на устройстве**.

> Это полная переработка проекта (ранее ZapDPI): удалены все заглушки,
> симуляторы трафика и фейковые логирования. Вся DPI-логика — реальный
> C-код ByeDPI через публичный API SwByeDPI.

---

## Возможности

### Реальный обход DPI

- Встроенный в SwByeDPI набор стратегий (`BuiltInDPIeStrategies`) — десятки
  готовых командных строк ByeDPI.
- Своя командная строка стратегии с теми же аргументами, что и в byedpi.
- Фильтрация по доменам: поле «Домены для обхода» через библиотечный
  генератор `SBDStrategy.generateWithAppliedDomains(_:)` — SwByeDPI сам
  строит корректный аргумент `--hosts` и оставляет домены второго уровня.
- Параметры ядра: адрес и порт SOCKS5, размер буфера, максимум соединений,
  TTL, флаги `-N` / `-U`. Несовместимые с iOS флаги отфильтровывает
  `SBDConfig` самой библиотеки.
- Кнопка **«Проверить через SOCKS5»** — настоящий HTTP-запрос через
  локальный прокси (фабрика `SBDURLSessionUtil`).

### Два режима работы

| Режим | Как работает | Подпись |
|-------|--------------|---------|
| **SOCKS-прокси** (по умолчанию) | `ByeDPI.start(args:)` поднимает реальный SOCKS5-прокси внутри приложения | Бесплатный Apple ID / xtool |
| **VPN-туннель** | `NETunnelProviderManager` + расширение `C0RDPITunnel` (`PacketTunnelProvider`): внутри расширения ByeDPI + [Tun2SocksKit](https://github.com/EbrahimTahernejad/Tun2SocksKit) заворачивают системный TUN-трафик в SOCKS5 | Платный Apple Developer + NetworkExtension |

Это ровно те три варианта сборки, которые описаны в документации SwByeDPI
(VPN-клиент / SOCKS-прокси / фоновый прокси). Режим с бесконечным тихим
аудио для фоновой работы прокси намеренно не используется — это костыль.

### Интерфейс

- SwiftUI, 3 вкладки: **Главная**, **Стратегии**, **Настройки**.
- На iOS 26 — настоящий **Liquid Glass** (`glassEffect`,
  `GlassEffectContainer`, `glassEffectID`): единая стеклянная
  закруглённая панель с морфящейся подсветкой.
- На iOS 17–25 — аккуратный фолбэк на `.ultraThinMaterial` с
  `matchedGeometryEffect`.
- Тактильный отклик на переключение вкладок.

### Приватность

- Приложение **не ведёт логирование** и не содержит экранов логов:
  вся прежняя имитация логов sing-box удалена.
- Трафик не покидает устройство: прокси локальный, сторонние аналитики
  и трекеры отсутствуют.

---

## Структура проекта

SwiftPM-пакет с двумя таргетами (как в официальном примере SwByeDPI):

```
C0RDPI/
├── Package.swift                     # C0RDPI (app) + C0RDPITunnel (NE)
├── xtool.yml                         # Сборка приложения через xtool
├── Support/
│   ├── Info.plist                    # Ключи приложения (merge с xtool)
│   ├── C0RDPI.entitlements           # Пустой файл для xtool-сборки
│   ├── Tunnel-Info.plist             # NSExtension → packet-tunnel
│   ├── Tunnel.entitlements           # NE-права расширения (Xcode)
│   └── C0RDPI.NE.entitlements        # NE-права приложения (Xcode)
└── Sources/
    ├── C0RDPI/                       # Основное приложение
    │   ├── C0RDPIApp.swift           # @main
    │   ├── Core/
    │   │   ├── AppSettings.swift     # Настройки + SBDConfig/SBDStrategy
    │   │   ├── ConnectionModel.swift # Единая модель: прокси / VPN
    │   │   ├── TunnelController.swift# NETunnelProviderManager (реальный)
    │   │   ├── TunnelConfig.swift     # Ключи providerConfiguration
    │   │   └── ProxyProbe.swift      # Проверка через SOCKS5
    │   └── UI/
    │       ├── RootView.swift        # Корень + переключение вкладок
    │       ├── GlassTabBar.swift     # Liquid Glass таб-бар
    │       ├── HomeView.swift        # Кнопка подключения, режим, проверка
    │       ├── StrategiesView.swift  # Стратегии, домены, аргументы
    │       └── SettingsView.swift    # Параметры ядра и туннеля
    └── C0RDPITunnel/                 # Network Extension (VPN-режим)
        ├── PacketTunnelProvider.swift
        ├── Socks5Tunnel+Async.swift
        └── TunnelKeys.swift
```

Зависимости SwiftPM:

- [`mIwr/SwByeDPI`](https://github.com/mIwr/SwByeDPI) — **локальный path-пакет**
  в `Vendor/SwByeDPI` на коммите `dd46b1c` (соответствует тегу `0.17.3+1`).
  Его автоматически клонирует `scripts/setup-deps.sh` при первой сборке.
  Такой способ нужен из-за бага xtool 1.24.x с branch-зависимостями
  (временному пакету не копируется `Package.resolved`, xtool PR #290).
- [`EbrahimTahernejad/Tun2SocksKit`](https://github.com/EbrahimTahernejad/Tun2SocksKit)
  точной версии `5.14.4` (проверенный checksum; у тега `5.20.0` он битый) —
  только для таргета расширения.

---

## Сборка через xtool (Linux / WSL, без Mac)

xtool — кроссплатформенная замена Xcode: <https://github.com/xtool-org/xtool>.

### Один клик без ручных команд (Windows → WSL)

В корне репозитория есть готовые лаунчеры:

| Файл | Действие |
|------|----------|
| **`C0RDPI-build.bat`** | Двойной клик: заходит в WSL-дистрибутив `Ubuntu`, обновляет `~/ZapDPI` и открывает меню сборки (установка на iPhone, только `.app`, VPN IPA, очистка) |
| **`C0RDPI-VPN-IPA.bat`** | Двойной клик: сразу собирает `dist/C0RDPI-vpn-unsigned.ipa` с `C0RDPITunnel.appex` для сторонней подписи |

Если у вас другой WSL-дистрибутив — поправьте строку `set WSL_DISTRO=Ubuntu`
в `.bat` (список: `wsl -l -q`).

Внутри WSL то же меню доступно вручную:

```bash
cd ~/ZapDPI
bash build.sh            # интерактивное меню
bash build.sh dev        # сразу xtool dev (сборка + установка на iPhone)
bash build.sh app        # только xtool dev build
bash build.sh ipa        # VPN IPA
bash build.sh clean      # очистить .build и пересобрать
```

### Предварительно

- WSL2 (Ubuntu) на Windows; для установки на iPhone — USB-проброс
  через `usbipd` и `usbmuxd` + `libimobiledevice-utils`.
- Swift 6.4 (`swift --version`).
- `Xcode.xip` (Xcode 27.1) для Darwin Swift SDK.
- Настроенный xtool: `xtool setup`, проверка `swift sdk list` → `darwin`.

Установка самого xtool:

```bash
curl -fL \
  "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" \
  -o xtool
chmod +x xtool
sudo mv xtool /usr/local/bin/
```

### Сборка и установка

```bash
git clone https://github.com/pizzjzz/ZapDPI.git C0RDPI
cd C0RDPI
xtool dev          # сборка + подпись + установка + запуск на iPhone
```

Только собрать бандл без установки:

```bash
xtool dev build    # результат в ./xtool/C0RDPI.app
```

> Команд `xtool generate` / `xtool export` не существует.

### Что реально работает в xtool-сборке

**Режим «SOCKS-прокси»** — полностью: в приложение компилируется
нативный `ByeDPIC` (C-код byedpi), `ByeDPI.start(args:)` поднимает
настоящий прокси, стратегии и проверка работают.

Системный VPN-режим в текущей xtool-сборке **не подписывается**:
в списке поддерживаемых entitlement xtool
(`Sources/XKit/Model/Entitlements/EntitlementTypes.swift`)
`NetworkExtensionEntitlement` закомментирован, а сам entitlement
требует платный Apple Developer. Поэтому:

- код VPN-туннеля в проекте **полный и рабочий** (скопирован с
  официального примера SwByeDPI);
- таргет `C0RDPITunnel` **не включён** в `xtool.yml`, чтобы не ломать
  сборку приложения;
- приложение в VPN-режиме использует настоящий
  `NETunnelProviderManager` и покажет реальную ошибку подписи, если
  entitlement отсутствует (фейкового «подключено» нет).

---

## VPN-режим: сборка в Xcode с платным Apple Developer

1. Откройте `Package.swift` в Xcode 16+ (или соберите xtool-проект
   и добавьте туда таргет расширения вручную).
2. Создайте App ID для приложения и расширения, включите
   **Network Extensions → Packet Tunnel** и **Personal VPN**.
3. Назначьте приложению `Support/C0RDPI.NE.entitlements`,
   расширению — `Support/Tunnel.entitlements`.
4. Bundle ID расширения должен заканчиваться на `.tun` относительно
   Bundle ID приложения: приложение вычисляет его как
   `Bundle.main.bundleIdentifier + ".tun"`
   (см. `TunnelController.providerBundleIdentifier`).
5. В `xtool.yml` для сборки с расширением добавьте:

   ```yaml
   extensions:
     - product: C0RDPITunnel
       bundleID: com.c0rdpi.tun
       infoPath: Support/Tunnel-Info.plist
       entitlementsPath: Support/Tunnel.entitlements
   ```

   Учтите: пока xtool не поддерживает NetworkExtension-entitlement,
   этот путь — для Xcode/ручной подписи.

### Сторонний сертификат / сервис подписи (Signulous и т.п.)

Проверьте, что профиль сервиса содержит `packet-tunnel-provider`
и что сервис подписывает вложенные `PlugIns/C0RDPITunnel.appex`.
Пошаговая проверка профиля и готовый скрипт сборки IPA с туннелем —
в [docs/ThirdParty-Signing.md](docs/ThirdParty-Signing.md):

```bash
bash scripts/build-vpn-ipa.sh   # dist/C0RDPI-vpn-unsigned.ipa
```

Адрес внутри туннеля: если в аргументах `-i` указан loopback,
`PacketTunnelProvider` подставляет реальный IPv4 адрес `en0`
(в NetworkExtension нельзя привязываться к `127.0.0.1`), либо
`0.0.0.0`; DNS и исключения локальных сетей настраиваются там же.

---

## Как пользоваться

1. На вкладке **Стратегии** выберите встроенную стратегию или впишите
   свою командную строку; при необходимости добавьте домены.
2. На вкладке **Главная** оставьте режим **SOCKS-прокси** (бесплатная
   подпись) и нажмите большую кнопку питания.
3. Статус «Активен» и зелёная точка порта означают, что
   `ByeDPI.proxyStarted == true` (реальное состояние C-ядра).
4. Кнопка **«Проверить через SOCKS5»** выполнит запрос через
   `127.0.0.1:10800` и покажет код ответа и время.
5. Для системного VPN (весь трафик устройства, фоновая работа) —
   режим **VPN-туннель** при наличии NetworkExtension-подписи.

Параметры сохраняются в
`Application Support/C0RDPI/settings.json`.

---

## Автоматическая сборка в GitHub Actions (без Mac и без локального SDK)

Самый простой способ получить IPA — облачный macOS-раннер: там предустановлен
Xcode 26.6 и iOS SDK 26.5, поэтому не нужен ни Xcode.xip, ни Darwin SDK из
Linux-инструкций.

Workflow `.github/workflows/build.yml`:

- запускается на каждый push в `main` и вручную
  (**Actions → Build C0RDPI IPA → Run workflow**, можно выбрать `proxy`/`vpn`/`both`);
- клонирует SwByeDPI в `Vendor/` через `scripts/setup-deps.sh`;
- ставит xtool 1.27.0 из официального `xtool.app.zip`;
- собирает `C0RDPI.app` через `xtool dev build`;
- для VPN-варианта подставляет `xtool.vpn.yml` и проверяет наличие
  `PlugIns/C0RDPITunnel.appex`;
- упаковывает два артефакта:
  - **`C0RDPI-proxy-ipa`** — SOCKS-прокси приложение;
  - **`C0RDPI-vpn-ipa`** — приложение + Packet Tunnel Extension;
- отдельный job **`release`** сам публикует IPA в GitHub Releases:
  - каждый push в `main` обновляет rolling-релиз
    [**`latest`**](https://github.com/pizzjzz/ZapDPI/releases/tag/latest) (pre-release);
  - push тега `vX.Y.Z` создаёт постоянный релиз.

### Где скачать IPA

- **Проще всего — [Releases → `latest`](https://github.com/pizzjzz/ZapDPI/releases/tag/latest)**:
  файлы `C0RDPI-proxy-unsigned.ipa` и `C0RDPI-vpn-unsigned.ipa` лежат там
  напрямую как `.ipa` (без вложенного zip).
- Либо артефакты конкретного прогона: страница **Actions → Build C0RDPI IPA →
  нужный run → Artifacts** (GitHub отдаёт их как `.zip`, внутри `.ipa`;
  хранение 30 дней).

IPA собраны adhoc (без постоянной подписи) — дальше загрузите их в свой
сервис подписи (Signulous и т.п.) или подпишите своим профилем. Для VPN-IPA
сервис обязан поддерживать entitlement `packet-tunnel-provider` и подпись
вложенного `.appex`.

---

## Благодарности и лицензии

- [hufrea/byedpi](https://github.com/hufrea/byedpi) — ядро обхода DPI.
- [mIwr/SwByeDPI](https://github.com/mIwr/SwByeDPI) — Swift-обёртка,
  стратегии, доменные списки и VPN-пример.
- [EbrahimTahernejad/Tun2SocksKit](https://github.com/EbrahimTahernejad/Tun2SocksKit)
  — Tun2SOCKS для Network Extension.

C0RDPI распространяется как есть в образовательных целях.
Соблюдайте законодательство вашей страны и лицензии зависимостей.
