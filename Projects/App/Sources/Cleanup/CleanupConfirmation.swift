import CleanerCore
import SwiftUI

extension View {
    /// 지우기 전에 개수와 크기를 보여 주고 묻는다. 첫 화면과 목록이 함께 쓴다.
    func cleanupConfirmation(plan: Binding<DeletionPlan?>, model: CleanupModel) -> some View {
        confirmationDialog(
            "고른 것을 지울까요?",
            isPresented: Binding(get: { plan.wrappedValue != nil }, set: { if !$0 { plan.wrappedValue = nil } }),
            presenting: plan.wrappedValue
        ) { plan in
            if !plan.runnable.isEmpty {
                Button("\(plan.runnable.count)개 지우기", role: .destructive) {
                    Task { await model.clean(plan) }
                }
            }
            Button("취소", role: .cancel) {}
        } message: { plan in
            Text(message(for: plan))
        }
    }

    private func message(for plan: DeletionPlan) -> String {
        var lines = ["\(plan.runnable.count)개 · \(Format.byteRange(minimum: plan.unsharedBytes, maximum: plan.allocatedBytes))"]
        let removes = plan.runnable.filter { $0.target.method == .remove }.count
        let trashes = plan.runnable.filter { $0.target.method == .moveToTrash }.count
        if removes > 0 {
            lines.append("\(removes)개는 바로 지우며 되돌릴 수 없습니다.")
        }
        if trashes > 0 {
            lines.append("\(trashes)개는 휴지통으로 옮깁니다. 휴지통을 비워야 공간이 생깁니다.")
        }
        let warnings = Set(plan.runnable.flatMap(\.warnings).filter { $0 != .spaceFreedOnlyAfterEmptyingTrash }.map(\.explanation))
        if !warnings.isEmpty {
            lines.append("주의: " + warnings.sorted().joined(separator: ", "))
        }
        if !plan.blocked.isEmpty {
            lines.append("건너뛰는 항목 \(plan.blocked.count)개: " + plan.blocked.prefix(3).map { "\($0.target.title)(\($0.blocker?.explanation ?? ""))" }.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }
}

/// 지운 결과 한 줄.
struct CleanupMessage: View {
    let model: CleanupModel

    var body: some View {
        if let message = model.lastActionMessage {
            let succeeded = message.hasPrefix("정리 완료")
            HStack(alignment: .firstTextBaseline) {
                Label(message, systemImage: succeeded ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(succeeded ? Color.green : Color.orange)
                    .lineLimit(3)
                Spacer()
                Button("닫기", systemImage: "xmark") { model.lastActionMessage = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
            }
            .font(.callout)
        }
    }
}

/// 찾는 동안 보여 주는 진행 상황.
struct CleanupScanningView: View {
    let model: CleanupModel

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("지울 것을 찾는 중")
                .font(.title2.weight(.semibold))
            Text("파일 \(model.progress.files.formatted())개 확인")
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Text(model.progress.currentPaths.first.map(CleanupModel.abbreviate) ?? " ")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 480)
            Button("취소") { model.cancel() }
        }
    }
}
