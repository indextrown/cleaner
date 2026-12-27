import ProjectDescription

let project = Project(
    name: "Cleaner",
    // 저장소 루트의 Package.swift. 코어 라이브러리(CleanerCore)를 Xcode에서 함께 열고 고칠 수 있다.
    packages: [
        .package(path: "../.."),
        .remote(url: "https://github.com/sparkle-project/Sparkle", requirement: .exact("2.11.0")),
    ],
    targets: [
        .target(
            name: "Cleaner",
            destinations: .macOS,
            product: .app,
            bundleId: "com.indextrown.Cleaner",
            deploymentTargets: .macOS("15.0"),
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDevelopmentRegion": "ko",
                    "CFBundleDisplayName": "Cleaner",
                    "CFBundleLocalizations": ["ko"],
                    "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                    "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                    "LSApplicationCategoryType": "public.app-category.utilities",
                    "NSHumanReadableCopyright": "© 2026 indextrown",
                    // 업데이트(Sparkle). 공개 열쇠의 짝은 GitHub 시크릿 SPARKLE_PRIVATE_KEY에 있다. docs/releasing.md 참고.
                    "SUFeedURL": "https://github.com/indextrown/cleaner/releases/latest/download/appcast.xml",
                    "SUPublicEDKey": "VbjpgpnMR9GSZzioIN/vdMghotjpk+XprPCJHXTwEj4=",
                    "SUEnableAutomaticChecks": true,
                    "SUScheduledCheckInterval": 86400,
                ]
            ),
            sources: ["Sources/**"],
            resources: ["Resources/**"],
            dependencies: [
                .package(product: "CleanerCore"),
                .package(product: "Sparkle"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    // Resources/AppIcon.icon. Icon Composer(Xcode에 들어 있음)로 열어 고친다.
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "MARKETING_VERSION": "0.1.2",
                    "CURRENT_PROJECT_VERSION": "3",
                    // 서명 팀은 Signing.xcconfig(git 제외)에 적는다.
                    // Tuist가 타깃에 넣는 기본값("-")이 xcconfig보다 우선하므로, 타깃 설정이 xcconfig 변수를 가리키게 한다.
                    "CODE_SIGN_STYLE": "Automatic",
                    "CODE_SIGN_IDENTITY": "$(CLEANER_CODE_SIGN_IDENTITY)",
                    // 공증에 필요한 hardened runtime은 scripts/release.sh가 켠다. ad-hoc 서명에 켜면 앱에 든 Sparkle을
                    // macOS가 막아(팀 ID가 없어 라이브러리 검증에 걸림) 앱이 켜지지 않는다.
                    "ENABLE_HARDENED_RUNTIME": "NO",
                    // 다른 앱의 파일을 읽고 지워야 해서 샌드박스를 쓰지 않는다.
                    "ENABLE_APP_SANDBOX": "NO",
                ],
                configurations: [
                    .debug(name: "Debug", xcconfig: .relativeToManifest("Configuration.xcconfig")),
                    .release(name: "Release", xcconfig: .relativeToManifest("Configuration.xcconfig")),
                ]
            )
        ),
    ]
)
