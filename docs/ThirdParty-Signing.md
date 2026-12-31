# Проверка стороннего сертификата/подписки для VPN-режима

VPN-туннель C0RDPI (`C0RDPITunnel`, Packet Tunnel Provider) заработает
только если подпись содержит право Network Extension. Сторонний сервис
подписи (Signulous, корпоративный/реселлерский сертификат и т.п.) может
как поддерживать расширения, так и **молча вырезать** `PlugIns/*.appex`
или entitlement. Проверьте это до сборки.

## 1. Что обязательно должно быть в provisioning-профиле

В профиле (`.mobileprovision`) и приложения, и расширения должны быть:

- `com.apple.developer.networking.networkextension` → массив, содержащий
  `packet-tunnel-provider` (в нашем расширении также запрошен `dns-settings`);
- профиль не истёк;
- для development/ad-hoc — UDID вашего iPhone в `ProvisionedDevices`
  (для enterprise/in-house этого списка нет, но сертификат должен быть
  доверен на устройстве);
- App Group **не требуется**: конфигурация передаётся в туннель через
  `providerConfiguration`.

## 2. Как расшифровать `.mobileprovision` в WSL/Linux

Файл профиля — это CMS-подписанный plist. OpenSSL извлекает содержимое:

```bash
openssl smime -inform DER -verify -noverify \
  -in profile.mobileprovision -out profile.plist

# Ключевые поля:
grep -aE 'networkextension|packet-tunnel|dns-settings|application-groups|ProvisionedDevices|TeamIdentifier|ExpirationDate|<key>Name</key>' profile.plist
```

Должны увидеть примерно:

```xml
<key>com.apple.developer.networking.networkextension</key>
<array>
  <string>packet-tunnel-provider</string>
  <string>dns-settings</string>
</array>
```

Если этого ключа нет — VPN этим сертификатом подписать **нельзя**.

## 3. Как проверить IPA, который вернул сервис подписи

Переименуйте `.ipa` в `.zip`, распакуйте:

```bash
unzip -q C0RDPI-signed.ipa -d extracted

# Расширение должно лежать здесь:
ls -la extracted/Payload/C0RDPI.app/PlugIns/
# Ожидаемо: C0RDPITunnel.appex

# Профиль приложения:
openssl smime -inform DER -verify -noverify \
  -in extracted/Payload/C0RDPI.app/embedded.mobileprovision \
  -out app.plist

# Профиль расширения:
openssl smime -inform DER -verify -noverify \
  -in extracted/Payload/C0RDPI.app/PlugIns/C0RDPITunnel.appex/embedded.mobileprovision \
  -out tunnel.plist

grep -a 'packet-tunnel-provider' app.plist tunnel.plist
```

Если папки `PlugIns` или `C0RDPITunnel.appex` нет — сервис не подписывает
вложенные расширения, VPN не будет работать.

## 4. О чём спросить поддержку сервиса

1. Поддерживаете ли вы **Network Extension / Packet Tunnel Provider**?
2. Подписываете ли вы вложенные `PlugIns/*.appex` внутри IPA?
3. Сохраняется ли entitlement `packet-tunnel-provider` в подписи?
4. Меняете ли вы Bundle ID приложения и расширения?

Последний пункт важен: приложение ищет туннель по идентификатору
`<BundleID приложения>.tun` (см. `TunnelController.providerBundleIdentifier`).
Если сервис меняет Bundle ID, он должен переименовать и расширение
с сохранением суффикса `.tun`, иначе система не найдёт провайдер.

## 5. Сборка IPA с туннелем для сервиса

Когда профиль/сервис поддерживает NE:

```bash
cd ~/ZapDPI
git pull
bash scripts/build-vpn-ipa.sh
# -> dist/C0RDPI-vpn-unsigned.ipa
```

Загрузите этот IPA в сервис подписи. Обычный `xtool dev` (без VPN)
по-прежнему собирает рабочую SOCKS-прокси версию и не требует NE-прав.

## 6. Если NE нет ни в одном профиле

Остаются только рабочие варианты:

- **SOCKS5-прокси ByeDPI** внутри приложения (бесплатная подпись,
  режим «SOCKS-прокси» на главном экране);
- платный Apple Developer Program ($99/год) с собственными App ID
  и включённым Network Extension — тогда VPN собирается через
  Xcode/macOS-раннер или ручную подпись `rcodesign`.
