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
        // Код приложения написан под актуальный API master (тег 0.17.3+1 == HEAD).
        .package(url: "https://github.com/mIwr/SwByeDPI.git", branch: "master"),
        .package(url: "https://github.com/EbrahimTahernejad/Tun2SocksKit.git", from: "5.14.4"),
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
