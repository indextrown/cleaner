import CleanerCore
import SwiftUI

/// 개발 도구가 남긴 것의 종류.
enum DeveloperCategory: CaseIterable {
    case xcode
    case simulators
    case projects
    case packages

    /// 시뮬레이터 런타임·캐시·복제본을 모은 묶음 이름. 기기는 하나씩 고르도록 따로 묶는다.
    static let simulatorGroup = "시뮬레이터 런타임·캐시"

    private static let simulatorRules: Set<String> = [
        "xcode.previews", "xcode.ibSupport", "xcode.playgroundDevices", "xcode.testDevices",
    ]
    /// 개발 도구가 아닌 묶음.
    private static let otherTools: Set<String> = ["앱 캐시", "앱 업데이트", "AI 대화 기록", "Codex"]

    static func isSimulator(ruleID: String) -> Bool {
        ruleID.hasPrefix("simulator.") || simulatorRules.contains(ruleID)
    }

    /// 개발 도구가 남긴 것이 아니면 nil.
    init?(_ entry: CleanupEntry) {
        guard let ruleID = entry.candidate?.rule.id ?? entry.systemItem?.ruleID,
              let tool = entry.candidate?.rule.tool ?? entry.systemItem?.tool,
              !Self.otherTools.contains(tool)
        else { return nil }
        if Self.isSimulator(ruleID: ruleID) {
            self = .simulators
        } else if case .project = entry.candidate?.group {
            self = .projects
        } else {
            self = tool == "Xcode" ? .xcode : .packages
        }
    }

    var title: String {
        switch self {
        case .xcode: "Xcode"
        case .simulators: "시뮬레이터"
        case .projects: "프로젝트 빌드 파일"
        case .packages: "패키지·도구 캐시"
        }
    }

    var subtitle: String {
        switch self {
        case .xcode: "DerivedData, 기기 지원 파일, 아카이브"
        case .simulators: "기기, 런타임, 프리뷰와 테스트용 복제본"
        case .projects: "node_modules, .build, Pods 등"
        case .packages: "npm, Gradle, CocoaPods, Homebrew, Docker 등"
        }
    }

    var systemImage: String {
        switch self {
        case .xcode: "hammer.fill"
        case .simulators: "iphone"
        case .projects: "folder.fill"
        case .packages: "shippingbox.fill"
        }
    }
}

/// 개발 도구가 남긴 것만 모아 지우는 화면. "파일 지우기"와 같은 찾기 결과와 선택을 쓰므로 다시 찾지 않는다.
struct DeveloperView: View {
    let model: CleanupModel

    var body: some View {
        VStack(spacing: 0) {
            if !model.hasFullDiskAccess {
                FullDiskAccessBanner { model.refreshFullDiskAccess() }
            }
            if model.isScanning {
                CleanupScanningView(model: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.hasScanned {
                CleanupListView(
                    model: model, title: MainTask.developer.title, parts: parts,
                    marksReview: true, expandedTitles: ["시뮬레이터 기기", DeveloperCategory.simulatorGroup]
                )
                .toolbar {
                    Button("다시 찾기", systemImage: "arrow.clockwise") { model.refresh() }
                        .labelStyle(.titleAndIcon)
                        .disabled(model.isCleaning)
                }
            } else {
                ContentUnavailableView {
                    Label("개발 도구가 남긴 것 찾기", systemImage: "hammer")
                } description: {
                    Text("Xcode 빌드 데이터, 시뮬레이터, node_modules, 패키지 캐시를 찾습니다.\n찾기만 하고, 지우기 전에 다시 묻습니다.")
                } actions: {
                    Button { model.refresh() } label: {
                        Text("지울 것 찾기").padding(.horizontal, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                }
                // 남은 높이를 채워야 위의 권한 안내가 가운데로 밀려 내려오지 않는다.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(MainTask.developer.title)
    }

    private var parts: [CleanupPart] {
        let entries = Dictionary(grouping: model.entries, by: DeveloperCategory.init)
        return DeveloperCategory.allCases.map {
            CleanupPart(title: $0.title, subtitle: $0.subtitle, systemImage: $0.systemImage, entries: entries[$0] ?? [])
        }
    }
}
