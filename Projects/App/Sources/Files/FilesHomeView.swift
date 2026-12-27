import CleanerCore
import SwiftUI

/// 파일 지우기에서 더 들어가는 화면.
enum FilesPage: String, Hashable {
    case safe
    case review
    case applications
    case space
}

/// 앱을 열면 처음 보이는 화면. 할 일은 "지울 것 찾기" 하나이고, 직접 골라 지우는 길은 그 아래에 작게 둔다.
struct FilesHomeView: View {
    let model: CleanupModel
    @State private var showsProjectRoots = false
    @State private var pendingPlan: DeletionPlan?

    var body: some View {
        VStack(spacing: 0) {
            if !model.hasFullDiskAccess {
                FullDiskAccessBanner { model.refreshFullDiskAccess() }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let volume = model.volume {
                        DiskUsageBar(
                            volume: volume,
                            reclaimMinimum: model.selected(among: model.entries(in: .safe)).reduce(0) { $0 + $1.unsharedBytes }
                        )
                    }
                    mainCard
                    otherWays
                }
                .frame(maxWidth: 640)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("파일 지우기")
        .sheet(isPresented: $showsProjectRoots) { ProjectRootsView(model: model) }
        .cleanupConfirmation(plan: $pendingPlan, model: model)
    }

    // MARK: - 할 일

    private var mainCard: some View {
        VStack(spacing: 12) {
            if model.isScanning {
                CleanupScanningView(model: model)
            } else if model.hasScanned {
                found
            } else {
                Text("지울 것을 찾아볼까요?")
                    .font(.title2.weight(.semibold))
                Text("캐시와 빌드 파일처럼 지워도 다시 생기는 것을 찾습니다.\n찾기만 하고, 지우기 전에 다시 묻습니다.")
                    .foregroundStyle(.secondary)
                Button { model.refresh() } label: {
                    Text("지울 것 찾기").padding(.horizontal, 12)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            if !model.isScanning {
                CleanupMessage(model: model)
                searchedPlaces
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.primary.opacity(0.05), in: .rect(cornerRadius: 14))
    }

    @ViewBuilder
    private var found: some View {
        let selected = model.selected(among: model.entries(in: .safe))
        let running = model.entries(in: .safe).filter { $0.runningApplication != nil && !model.selection.contains($0.id) }.count
        Label(CleanupSection.safe.title, systemImage: CleanupSection.safe.systemImage)
            .font(.headline)
            .foregroundStyle(CleanupSection.safe.tint)
        if model.entries(in: .safe).isEmpty {
            Text("지금은 지울 것이 없습니다")
                .font(.title2.weight(.semibold))
            Button("다시 찾기") { model.refresh() }
        } else {
            Text(Format.byteRange(
                minimum: selected.reduce(0) { $0 + $1.unsharedBytes },
                maximum: selected.reduce(0) { $0 + $1.bytes }
            ))
            .font(.system(size: 34, weight: .semibold))
            .monospacedDigit()
            .help(Format.byteRangeHelp)
            Text("\(selected.count)개 · \(CleanupSection.safe.subtitle)" + (running > 0 ? "\n실행 중인 앱의 캐시 \(running)개는 뺐습니다" : ""))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button { pendingPlan = model.plan(for: selected) } label: {
                    Text(model.isCleaning ? "지우는 중…" : "지우기").padding(.horizontal, 12)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(selected.isEmpty || model.isCleaning)
                NavigationLink("목록 보기", value: FilesPage.safe)
                Button("다시 찾기") { model.refresh() }
                    .disabled(model.isCleaning)
            }
            .controlSize(.large)
        }
    }

    private var searchedPlaces: some View {
        let roots = model.projectRoots.map { $0 == NSHomeDirectory() ? "홈 폴더 전체" : CleanupModel.abbreviate($0) }
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text("찾는 곳: " + (roots.isEmpty ? "캐시와 시뮬레이터" : roots.joined(separator: ", ")))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button("바꾸기") { showsProjectRoots = true }
                    .buttonStyle(.link)
            }
            if !model.skippedRoots.isEmpty {
                Label(
                    "권한이 없어 건너뛴 폴더: " + model.skippedRoots.map(CleanupModel.abbreviate).joined(separator: ", "),
                    systemImage: "lock"
                )
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    // MARK: - 직접 골라 지우기

    private var otherWays: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("직접 골라 지우기")
                .font(.headline)
            VStack(spacing: 0) {
                if model.hasScanned, !model.isScanning {
                    let review = model.entries(in: .review)
                    row(
                        .review, title: CleanupSection.review.title, systemImage: CleanupSection.review.systemImage, tint: .orange,
                        detail: "시뮬레이터, 가상환경, 대화 기록처럼 보고 정해야 하는 것",
                        value: review.isEmpty ? "없음" : Format.bytes(review.reduce(0) { $0 + $1.bytes })
                    )
                    Divider().padding(.leading, 52)
                }
                row(
                    .applications, title: "앱 지우기", systemImage: "square.grid.2x2.fill", tint: .blue,
                    detail: "안 쓰는 앱을 남은 데이터까지 함께 지웁니다"
                )
                Divider().padding(.leading, 52)
                row(
                    .space, title: "큰 파일·폴더 찾기", systemImage: "chart.pie.fill", tint: .purple,
                    detail: "무엇이 공간을 차지하는지 크기순으로 봅니다"
                )
            }
            .background(Color.primary.opacity(0.05), in: .rect(cornerRadius: 14))
        }
    }

    private func row(
        _ page: FilesPage, title: String, systemImage: String, tint: Color, detail: String, value: String? = nil
    ) -> some View {
        NavigationLink(value: page) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.medium)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if let value {
                    Text(value).monospacedDigit().foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
