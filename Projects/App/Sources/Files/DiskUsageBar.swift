import CleanerCore
import SwiftUI

/// 디스크 사용량 막대. 선택한 항목을 정리하면 확실히 비워지는 만큼을 사용량 끝에 초록색으로 겹쳐 보여 준다.
struct DiskUsageBar: View {
    let volume: VolumeUsage
    let reclaimMinimum: Int64

    var body: some View {
        let capacity = Double(max(volume.capacityBytes, 1))
        let used = Double(volume.containerUsedBytes)
        let reclaim = Double(min(reclaimMinimum, volume.containerUsedBytes))
        let isLow = Double(volume.availableBytes) / capacity < 0.1
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label(FileManager.default.displayName(atPath: "/"), systemImage: "internaldrive")
                    .font(.headline)
                Text("\(Format.bytes(volume.containerUsedBytes)) / \(Format.bytes(volume.capacityBytes)) 사용")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                Text("남은 공간 \(Format.bytes(volume.availableBytes))")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(isLow ? Color.red : Color.primary)
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Rectangle().fill(.quaternary)
                    Rectangle().fill(isLow ? Color.red.opacity(0.8) : Color.accentColor)
                        .frame(width: width * used / capacity)
                    Rectangle().fill(Color.green)
                        .frame(width: width * reclaim / capacity)
                        .offset(x: width * (used - reclaim) / capacity)
                }
                .clipShape(Capsule())
            }
            .frame(height: 10)
            if reclaimMinimum > 0 {
                HStack(spacing: 6) {
                    Circle().fill(Color.green).frame(width: 8, height: 8)
                    Text("지워도 되는 것을 지우면 비워지는 만큼")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}
