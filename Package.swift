// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "C0RDPI",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        // Основное приложение (собирается xtool в C0RDPI.app).
        .library(name: "C0RDPI", targets: ["C0RDPI"]),
        // Network Extension: PacketTunnelProvider для системного VPN-режима.
        // Собирается отдельно в Xcode (требуется платный Apple Developer).
        .library(name: "C0RDPITunnel", targets: ["C0RDPITunnel"]),
    ],
    dependencies: [
        // SwByeDPI подключается как ЛОКАЛЬНЫЙ path-пакет (Vendor/SwByeDPI),
        // который готовит scripts/setup-deps.sh на точном коммите.
        // Это обходит баг xtool 1.24.x: branch-зависимости ломают сборку
        // ("a resolved file is required ... .xtool-tmp/Package.resolved",
        // xtool PR #290). Локальный пакет не имеет revision-requirement.
        .package(path: "Vendor/SwByeDPI"),
        // Точная версия: у тега 5.20.0 битый checksum артефакта,
        // а 5.14.4 — версия, на которой тестировал пример SwByeDPI,
        // и её checksum совпадает с опубликованным архивом.
        .package(url: "https://github.com/EbrahimTahernejad/Tun2SocksKit.git", exact: "5.14.4"),
    ],
    targets: [
        .target(
            name: "C0RDPI",
            dependencies: [
                .product(name: "SwByeDPI", package: "SwByeDPI"),
                .product(name: "ByeDPIKit", package: "SwByeDPI"),
            ],
            linkerSettings: [
                .linkedFramework("NetworkExtension"),
            ]
        ),
        .target(
            name: "C0RDPITunnel",
            dependencies: [
                .product(name: "ByeDPIKit", package: "SwByeDPI"),
                .product(name: "Tun2SocksKit", package: "Tun2SocksKit"),
            ],
            linkerSettings: [
                .linkedFramework("NetworkExtension"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("SystemConfiguration"),
            ]
        ),
    ],
    swiftLanguageVersions: [.v5]
)
