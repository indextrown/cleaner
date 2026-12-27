import AppKit
import CleanerCore
import SwiftUI

/// 목록의 한 부분. 제목 줄에서 한꺼번에 고를 수 있다.
struct CleanupPart: Identifiable {
    let title: String
    let subtitle: String
    let systemImage: String
    let entries: [CleanupEntry]

    var id: String { title }
}

/// 찾은 것의 목록. 프로젝트나 도구로 묶어 보여 주고, 고른 것만 지운다.
struct CleanupListView: View {
    @Bindable var model: CleanupModel
    let title: String
    let parts: [CleanupPart]
    /// 두 등급이 섞인 목록이면 보고 정해야 하는 묶음에 표시를 붙인다.
    var marksReview = false
    /// 처음부터 펼쳐 둘 묶음 이름.
    var expandedTitles: Set<String> = []
    @State private var expandedGroups: Set<String> = []
    @State private var pendingPlan: DeletionPlan?

    var body: some View {
        VStack(spacing: 0) {
            content
            actionBar
        }
        .navigationTitle(title)
        .cleanupConfirmation(plan: $pendingPlan, model: model)
        .onAppear {
            // 개발·확인용 실행 인자 `-expandAll YES`면 모든 묶음을 펼친다.
            let expandsAll = UserDefaults.standard.bool(forKey: "expandAll")
            expandedGroups = Set(parts.flatMap { model.groups(of: $0.entries) }
                .filter { expandsAll || expandedTitles.contains($0.title) }
                .map(\.id))
        }
    }

    // MARK: - 목록

    @ViewBuilder
    private var content: some View {
        if parts.allSatisfy(\.entries.isEmpty) {
            ContentUnavailableView("찾은 것이 없습니다", systemImage: "checkmark.circle")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // List의 펼침 화살표는 줄 맨 위에 붙어 체크박스와 어긋나므로, 열 너비를 고정한 줄을 직접 그린다.
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(parts.filter { !$0.entries.isEmpty }) { part in
                        let groups = model.groups(of: part.entries)
                        // 제목 줄과 이름이 같은 묶음 하나뿐이면(Xcode) 같은 줄을 두 번 보여 주지 않고 제목 줄에서 펼친다.
                        let onlyGroup = groups.count == 1 && groups[0].title == part.title ? groups[0] : nil
                        Section {
                            ForEach(groups) { group in
                                if onlyGroup == nil {
                                    groupRow(group, largestBytes: groups.first?.bytes ?? 1)
                                }
                                if expandedGroups.contains(group.id) {
                                    ForEach(group.entries) { entry in
                                        entryRow(entry)
                                    }
                                }
                                Divider()
                                    .padding(.leading, RowLayout.edge)
                            }
                        } header: {
                            partHeader(part, group: onlyGroup)
                        }
                    }
                    if parts.contains(where: { $0.entries.contains { $0.section == .review } }), !model.leftoverAssets.isEmpty {
                        leftovers
                    }
                }
                .padding(.bottom, 4)
            }
        }
    }

    /// 부분의 이름과 전체 선택. 스크롤해도 위에 붙어 있어 가려지지 않는다.
    /// `group`이 있으면 그 묶음을 제목 줄에서 펼치고 접는다.
    private func partHeader(_ part: CleanupPart, group: CleanupGroup?) -> some View {
        let ids = part.entries.map(\.id)
        return VStack(spacing: 0) {
            HStack(spacing: RowLayout.gap) {
                if let group {
                    expansionButton(group)
                } else {
                    Color.clear
                        .frame(width: RowLayout.chevron, height: 1)
                }
                SelectionBox(state: model.selectionState(of: ids)) { model.toggle(ids) }
                    .frame(width: RowLayout.checkbox)
                Label(part.title, systemImage: part.systemImage)
                    .font(.headline)
                Text(part.subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(Format.byteRange(
                    minimum: part.entries.reduce(0) { $0 + $1.unsharedBytes },
                    maximum: part.entries.reduce(0) { $0 + $1.bytes }
                ))
                .font(.headline)
                .monospacedDigit()
                .fixedSize()
                .help(Format.byteRangeHelp)
            }
            .padding(.horizontal, RowLayout.edge)
            .padding(.vertical, 9)
            Divider()
        }
        .background(.bar)
    }

    @ViewBuilder
    private var leftovers: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("등록이 풀렸는데 남은 시뮬레이터 런타임 에셋")
                .font(.headline)
            Text("macOS가 보호하는 폴더라 관리자 권한으로도 지울 수 없습니다. 몇 분 뒤 다시 확인하고, 계속 남으면 Xcode > 설정 > Components를 확인하세요.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, RowLayout.edge)
        .padding(.top, 18)
        .padding(.bottom, 6)
        ForEach(model.leftoverAssets) { asset in
            leftoverRow(asset)
        }
    }

    private func toggleExpansion(_ group: CleanupGroup) {
        if expandedGroups.remove(group.id) == nil { expandedGroups.insert(group.id) }
    }

    private func expansionButton(_ group: CleanupGroup) -> some View {
        let isExpanded = expandedGroups.contains(group.id)
        return Button { toggleExpansion(group) } label: {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                .frame(width: RowLayout.chevron, height: RowLayout.checkbox)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isExpanded ? "접기" : "펼치기")
    }

    private func groupRow(_ group: CleanupGroup, largestBytes: Int64) -> some View {
        let ids = group.entries.map(\.id)
        let runningCount = group.entries.filter { $0.runningApplication != nil }.count
        return HStack(spacing: RowLayout.gap) {
            expansionButton(group)
            SelectionBox(state: model.selectionState(of: ids)) { model.toggle(ids) }
                .frame(width: RowLayout.checkbox)
            GroupIcon(group: group)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let path = group.path {
                        Text((path as NSString).lastPathComponent)
                            .fontWeight(.medium)
                            .lineLimit(1)
                        Text(CleanupModel.abbreviate((path as NSString).deletingLastPathComponent))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.head)
                    } else {
                        Text(group.title)
                            .fontWeight(.medium)
                            .lineLimit(1)
                    }
                    if let note = group.note {
                        Badge(text: note, color: .secondary)
                    }
                    if marksReview, group.section == .review {
                        Badge(text: "보고 정하기", color: .orange)
                    }
                    if runningCount > 0 {
                        Badge(text: "실행 중인 앱 \(runningCount)개", color: .orange)
                    }
                }
                SizeBar(fraction: Double(group.bytes) / Double(max(largestBytes, 1)), tint: group.section.tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.byteRange(minimum: group.unsharedBytes, maximum: group.bytes))
                    .monospacedDigit()
                    .help(Format.byteRangeHelp)
                Text("\(group.entries.count)개")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .fixedSize()
            .frame(minWidth: RowLayout.size, alignment: .trailing)
        }
        .padding(.horizontal, RowLayout.edge)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { toggleExpansion(group) }
    }

    private func entryRow(_ entry: CleanupEntry) -> some View {
        let path = entry.candidate?.path ?? entry.systemItem?.path
        return HStack(spacing: RowLayout.gap) {
            SelectionBox(state: model.selection.contains(entry.id) ? .all : .none) { model.toggle([entry.id]) }
                .frame(width: RowLayout.icon)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.title)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let application = entry.runningApplication {
                        Badge(text: "\(application) 실행 중", color: .orange)
                    }
                }
                Text(entry.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if let sizeNote = entry.sizeNote {
                    Label(sizeNote, systemImage: "square.on.square")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
                if let restore = entry.restore {
                    Label("지우면: \(restore)", systemImage: "arrow.uturn.backward")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let path {
                Button { Finder.reveal([path]) } label: {
                    Image(systemName: "magnifyingglass.circle")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Finder에서 보기")
            }
            Text(Format.byteRange(minimum: entry.unsharedBytes, maximum: entry.bytes))
                .monospacedDigit()
                .help(Format.byteRangeHelp)
                .fixedSize()
                .frame(minWidth: RowLayout.size, alignment: .trailing)
        }
        .padding(.leading, RowLayout.iconLeading)
        .padding(.trailing, RowLayout.edge)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.03))
        .contextMenu {
            if let path {
                Button("Finder에서 보기") { Finder.reveal([path]) }
            }
        }
    }

    private func leftoverRow(_ asset: LeftoverRuntimeAsset) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(asset.platform) \(asset.version) (\(asset.build))")
                Text(asset.isNeverCollected ? "macOS가 자동으로 지우지 않도록 표시됨(NeverCollected)" : "macOS가 필요할 때 지울 수 있음")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Format.bytes(asset.bytes))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: RowLayout.size, alignment: .trailing)
        }
        .padding(.leading, RowLayout.edge + RowLayout.chevron + RowLayout.gap)
        .padding(.trailing, RowLayout.edge)
        .padding(.vertical, 6)
    }

    // MARK: - 아래 막대

    private var actionBar: some View {
        let selected = model.selected(among: parts.flatMap(\.entries))
        let bytes = selected.reduce(0) { $0 + $1.bytes }
        let unsharedBytes = selected.reduce(0) { $0 + $1.unsharedBytes }
        return VStack(alignment: .leading, spacing: 0) {
            Divider()
            CleanupMessage(model: model)
                .padding(.horizontal, 16)
                .padding(.top, model.lastActionMessage == nil ? 0 : 10)
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selected.isEmpty ? "선택한 항목 없음" : "\(selected.count)개 선택")
                        .font(.headline)
                    Text(selected.isEmpty
                        ? "목록에서 지울 것을 고르세요"
                        : "\(Format.byteRange(minimum: unsharedBytes, maximum: bytes)) 비워집니다")
                        .font(.callout)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("휴지통으로 옮기기", isOn: $model.moveToTrash)
                    .toggleStyle(.checkbox)
                    .help("휴지통으로 옮기면 되돌릴 수 있지만, 휴지통을 비워야 공간이 생깁니다. 도구 명령으로 정리하는 항목은 해당하지 않습니다.")
                Button { pendingPlan = model.plan(for: selected) } label: {
                    Label(model.isCleaning ? "지우는 중…" : "지우기", systemImage: "trash")
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(selected.isEmpty || model.isCleaning)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(.bar)
    }
}

/// 정리 목록의 열 너비. 등급 막대, 묶음 줄, 항목 줄이 같은 값을 써서 화살표·체크박스·아이콘 열이 세로로 맞는다.
private enum RowLayout {
    static let edge: CGFloat = 16
    static let chevron: CGFloat = 14
    static let checkbox: CGFloat = 20
    static let icon: CGFloat = 24
    static let gap: CGFloat = 8
    static let size: CGFloat = 84
    /// 묶음 아이콘이 시작하는 자리. 펼친 항목의 체크박스를 아이콘과 같은 너비로 여기에 둔다.
    static let iconLeading = edge + chevron + gap + checkbox + gap
}

extension CleanupSection {
    var tint: Color {
        switch self {
        case .safe: .green
        case .review: .orange
        }
    }
}

/// 묶음 아이콘. 프로젝트는 Finder 폴더 아이콘, 앱이 있는 도구는 앱 아이콘, 나머지는 기호로 보여 준다.
private struct GroupIcon: View {
    let group: CleanupGroup

    private static let applicationIdentifiers = [
        "Xcode": "com.apple.dt.Xcode",
        "Android": "com.google.android.studio",
        "Docker": "com.docker.docker",
        "시뮬레이터 기기": "com.apple.iphonesimulator",
        DeveloperCategory.simulatorGroup: "com.apple.iphonesimulator",
        "Codex": "com.openai.codex",
    ]

    var body: some View {
        if let image = image {
            Image(nsImage: image)
                .resizable()
                .frame(width: RowLayout.icon, height: RowLayout.icon)
        } else {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(group.section.tint.gradient, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .frame(width: RowLayout.icon, height: RowLayout.icon)
        }
    }

    private var image: NSImage? {
        if let path = group.path { return IconCache.icon(for: path) }
        guard let identifier = Self.applicationIdentifiers[group.title],
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)
        else { return nil }
        return IconCache.icon(for: url.path)
    }

    private var symbol: String {
        switch group.title {
        case "npm", "pnpm", "Yarn", "Bun", "JavaScript": "shippingbox.fill"
        case "Gradle", "Maven", "CMake", "Cargo", "Go", "SwiftPM", "Carthage", "CocoaPods": "cube.box.fill"
        case "Python", "PyInstaller": "chevron.left.forwardslash.chevron.right"
        case "Flutter": "bird.fill"
        case "Xcode": "hammer.fill"
        case "Android": "iphone"
        case "앱 캐시": "square.stack.3d.up.fill"
        case "기타 도구 캐시": "wrench.and.screwdriver.fill"
        case "Homebrew": "mug.fill"
        case "AI 대화 기록": "bubble.left.and.bubble.right.fill"
        case "앱 업데이트": "arrow.down.app.fill"
        case "Codex": "terminal.fill"
        case "시뮬레이터 기기", DeveloperCategory.simulatorGroup: "iphone"
        default: "folder.fill"
        }
    }
}

/// 묶음 크기를 가장 큰 묶음과 견준 막대.
struct SizeBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(tint.opacity(0.75))
                .frame(width: max(proxy.size.width * fraction, 3))
        }
        .frame(height: 4)
    }
}

/// 전체·일부·없음 세 상태를 가진 체크박스.
struct SelectionBox: View {
    let state: SelectionState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .foregroundStyle(state == .none ? Color.secondary : Color.accentColor)
                .imageScale(.large)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state == .all ? "선택됨" : state == .some ? "일부 선택됨" : "선택 안 됨")
    }

    private var symbol: String {
        switch state {
        case .none: "square"
        case .some: "minus.square.fill"
        case .all: "checkmark.square.fill"
        }
    }
}

struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}
