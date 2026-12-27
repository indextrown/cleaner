import SwiftUI

/// 사이드바의 한 줄. 사용자가 하려는 일 하나이고, 기능이 늘면 여기에 더한다.
enum MainTask: String, CaseIterable, Identifiable {
    case files
    case developer
    case running

    var id: Self { self }

    var title: String {
        switch self {
        case .files: "파일 지우기"
        case .developer: "개발 파일 지우기"
        case .running: "실행 중인 것 끄기"
        }
    }

    var systemImage: String {
        switch self {
        case .files: "trash"
        case .developer: "hammer"
        case .running: "power"
        }
    }
}

struct RootView: View {
    @State private var task: MainTask? = .files
    @State private var filesPath: [FilesPage] = []
    @State private var cleanup = CleanupModel()
    @State private var running = RunningModel()
    @State private var explorer = ExplorerModel()
    @State private var applications = ApplicationsModel()

    var body: some View {
        NavigationSplitView {
            List(MainTask.allCases, selection: $task) { task in
                Label(task.title, systemImage: task.systemImage)
                    .tag(task)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
        } detail: {
            switch task ?? .files {
            case .files:
                NavigationStack(path: $filesPath) {
                    FilesHomeView(model: cleanup)
                        .navigationDestination(for: FilesPage.self, destination: filesPage)
                }
            case .developer:
                DeveloperView(model: cleanup)
            case .running:
                RunningView(model: running)
            }
        }
        .task { applyLaunchArguments() }
    }

    @ViewBuilder
    private func filesPage(_ page: FilesPage) -> some View {
        switch page {
        case .safe: sectionList(.safe)
        case .review: sectionList(.review)
        case .applications: ApplicationsView(model: applications)
        case .space: ExplorerView(model: explorer, cleanupEntries: cleanup.entries)
        }
    }

    private func sectionList(_ section: CleanupSection) -> some View {
        CleanupListView(model: cleanup, title: section.title, parts: [
            CleanupPart(
                title: "모두 선택", subtitle: section.subtitle, systemImage: section.systemImage,
                entries: cleanup.entries(in: section)
            ),
        ])
    }

    /// 개발·확인용 실행 인자. 예: `open Cleaner.app --args -section applications`, `-scan ~/Projects`
    private func applyLaunchArguments() {
        let defaults = UserDefaults.standard
        let section = defaults.string(forKey: "section")
        if let page = section.flatMap(FilesPage.init(rawValue:)) {
            filesPath = [page]
        } else if let task = section.flatMap(MainTask.init(rawValue:)) {
            self.task = task
        }
        if let path = defaults.string(forKey: "scan") {
            explorer.scan(path == "data" ? .dataVolume : .folder((path as NSString).expandingTildeInPath))
        }
        // `-cleanup YES`면 지울 것을 바로 찾는다. `-cleanupReport <파일>`이면 끝난 뒤 요약을 남긴다.
        if defaults.bool(forKey: "cleanup") {
            cleanup.refresh()
        }
    }
}
