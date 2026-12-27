import AppKit
import Observation
import Sparkle

/// 새 버전을 받는 방식. 사용자가 설정에서 고른다.
enum UpdateMode: String, CaseIterable, Identifiable {
    case silent
    case ask
    case manual

    var id: Self { self }

    var title: String {
        switch self {
        case .silent: "조용히 업데이트"
        case .ask: "물어보고 업데이트"
        case .manual: "직접 확인"
        }
    }

    var detail: String {
        switch self {
        case .silent: "내려받아 두고, Cleaner를 끌 때 바꿉니다"
        case .ask: "바뀐 점을 보여 주고 허락을 받습니다"
        case .manual: "내가 누를 때만 찾아봅니다"
        }
    }
}

/// Sparkle로 새 버전을 찾아 설치한다. 업데이트 목록은 GitHub 릴리스의 `appcast.xml`이다(Info.plist의 `SUFeedURL`).
@Observable
@MainActor
final class Updater: NSObject, SPUUpdaterDelegate {
    private static let lastVersionKey = "lastVersion"

    /// Sparkle이 저장하는 두 설정에서 읽은 값. 업데이트 창의 "자동으로 설치" 체크도 같은 설정을 바꾸므로 따로 저장하지 않는다.
    private(set) var mode = UpdateMode.ask
    private(set) var lastCheck: Date?
    /// 창 아래에 잠깐 보여 주는 안내.
    private(set) var notice: String?

    @ObservationIgnored private var controller: SPUStandardUpdaterController?

    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    func start() {
        guard controller == nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        refresh()
        tellIfUpdated()
    }

    /// 업데이트 창에서 바뀐 설정과 마지막 확인 시각을 다시 읽는다.
    func refresh() {
        guard let updater = controller?.updater else { return }
        mode = !updater.automaticallyChecksForUpdates ? .manual : updater.automaticallyDownloadsUpdates ? .silent : .ask
        lastCheck = updater.lastUpdateCheckDate
    }

    func select(_ mode: UpdateMode) {
        guard let updater = controller?.updater else { return }
        updater.automaticallyChecksForUpdates = mode != .manual
        updater.automaticallyDownloadsUpdates = mode == .silent
        refresh()
    }

    func check() {
        controller?.checkForUpdates(nil)
    }

    /// 새 버전으로 바뀐 뒤 처음 켜졌으면 한 번 알려 준다.
    private func tellIfUpdated() {
        let last = UserDefaults.standard.string(forKey: Self.lastVersionKey)
        UserDefaults.standard.set(Self.currentVersion, forKey: Self.lastVersionKey)
        guard let last, last != Self.currentVersion else { return }
        notice = "Cleaner \(Self.currentVersion) 버전으로 바뀌었습니다"
        Task {
            try? await Task.sleep(for: .seconds(6))
            notice = nil
        }
    }

    // MARK: - SPUUpdaterDelegate

    /// 업데이트를 허락했어도 정리나 스캔을 하는 중이면 끝난 뒤에 앱을 다시 켠다.
    func updater(
        _ updater: SPUUpdater,
        shouldPostponeRelaunchForUpdate item: SUAppcastItem,
        untilInvokingBlock installHandler: @escaping () -> Void
    ) -> Bool {
        guard BackgroundActivity.isRunning else { return false }
        notice = "하던 작업이 끝나면 업데이트합니다"
        Task {
            while BackgroundActivity.isRunning {
                try? await Task.sleep(for: .seconds(1))
            }
            installHandler()
        }
        return true
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        refresh()
    }
}
