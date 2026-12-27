import CleanerCore
import SwiftUI

/// 디스크 전체를 종류별로 나눈 화면. 칸을 펼쳐 폴더를 열면 폴더별 표로 넘어가 거기서 지운다.
struct StorageBucketsView: View {
    let model: ExplorerModel
    let cleanupEntries: [CleanupEntry]
    @State private var expanded: Set<String> = []

    private var systemBuckets: [StorageBucket] { model.buckets.filter(\.isSystemData) }
    private var otherBuckets: [StorageBucket] { model.buckets.filter { !$0.isSystemData } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                summary
                Divider()
                sectionHeader("시스템 데이터로 보이는 공간", detail: "설정 앱의 \"시스템 데이터\"에 들어가는 것으로 보이는 칸")
                ForEach(systemBuckets) { bucketRow($0, largest: systemBuckets.first?.bytes ?? 1) }
                sectionHeader("그 밖의 공간", detail: "설정 앱에서 문서·응용 프로그램·macOS로 따로 나오는 칸")
                    .padding(.top, 12)
                ForEach(otherBuckets) { bucketRow($0, largest: otherBuckets.first?.bytes ?? 1) }
            }
            .padding(.bottom, 16)
        }
    }

    // MARK: - 요약

    private var summary: some View {
        let buckets = systemBuckets
        let minimum = buckets.reduce(0) { $0 + $1.unsharedBytes }
        let maximum = buckets.reduce(0) { $0 + $1.bytes }
        let byKind = Dictionary(grouping: buckets, by: \.kind).mapValues { $0.reduce(0) { $0 + $1.bytes } }
        let kinds = StorageKind.allCases.filter { (byKind[$0] ?? 0) > 0 }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("시스템 데이터로 보이는 공간")
                    .font(.headline)
                Text(Format.byteRange(minimum: minimum, maximum: maximum))
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .help(Format.byteRangeHelp)
                Spacer()
                if let volume = model.volume {
                    Text("볼륨 사용 \(Format.bytes(volume.containerUsedBytes)) / \(Format.bytes(volume.capacityBytes))")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            GeometryReader { proxy in
                HStack(spacing: 1) {
                    ForEach(kinds, id: \.self) { kind in
                        Rectangle()
                            .fill(kind.color)
                            .frame(width: max(proxy.size.width * Double(byKind[kind] ?? 0) / Double(max(maximum, 1)) - 1, 2))
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)
            HStack(spacing: 14) {
                ForEach(kinds, id: \.self) { kind in
                    HStack(spacing: 5) {
                        Circle().fill(kind.color).frame(width: 8, height: 8)
                        Text("\(kind.title) \(Format.bytes(byKind[kind] ?? 0))")
                            .monospacedDigit()
                    }
                    .help(kind.advice)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Label(
                "설정 앱이 어떤 폴더를 시스템 데이터로 치는지는 공개되어 있지 않아 대략적인 분류입니다. 설정 앱 값과 차이가 날 수 있습니다.",
                systemImage: "info.circle"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
        }
        .padding(16)
    }

    private func sectionHeader(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 6)
    }

    // MARK: - 칸

    private enum Column {
        static let edge: CGFloat = 16
        static let chevron: CGFloat = 14
        static let icon: CGFloat = 24
        static let gap: CGFloat = 8
        static let size: CGFloat = 84
        static var childLeading: CGFloat { edge + chevron + gap + icon + gap }
    }

    @ViewBuilder
    private func bucketRow(_ bucket: StorageBucket, largest: Int64) -> some View {
        let isExpanded = expanded.contains(bucket.id)
        let cleanable = StorageBreakdown.cleanableBytes(in: bucket, entries: cleanupEntries)
        let toggle = {
            guard !bucket.children.isEmpty else { return }
            if isExpanded { expanded.remove(bucket.id) } else { expanded.insert(bucket.id) }
        }
        HStack(spacing: Column.gap) {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                .frame(width: Column.chevron)
                .opacity(bucket.children.isEmpty ? 0 : 1)
            Image(systemName: bucket.systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(bucket.kind.color.gradient, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .frame(width: Column.icon)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(bucket.title)
                        .fontWeight(.medium)
                    Badge(text: bucket.kind.title, color: bucket.kind.color)
                        .help(bucket.kind.advice)
                    if bucket.isPartiallyMeasured {
                        Badge(text: "권한이 없어 일부만 읽음", color: .orange)
                    }
                }
                Text(bucket.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if cleanable.maximum > 0 {
                    Label(
                        "찾아 둔 것 중 여기 있는 것: \(Format.byteRange(minimum: cleanable.minimum, maximum: cleanable.maximum))",
                        systemImage: "sparkles"
                    )
                    .font(.caption)
                    .foregroundStyle(.green)
                }
                SizeBar(fraction: Double(bucket.bytes) / Double(max(largest, 1)), tint: bucket.kind.color)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(Format.byteRange(minimum: bucket.unsharedBytes, maximum: bucket.bytes))
                .monospacedDigit()
                .help(Format.byteRangeHelp)
                .fixedSize()
                .frame(minWidth: Column.size, alignment: .trailing)
        }
        .padding(.horizontal, Column.edge)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        if isExpanded {
            ForEach(bucket.children) { child in
                HStack(spacing: Column.gap) {
                    Text(child.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("열기") { model.open(path: child.path) }
                        .buttonStyle(.link)
                    Button { Finder.reveal([child.path]) } label: {
                        Image(systemName: "magnifyingglass.circle")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Finder에서 보기")
                    Text(Format.byteRange(minimum: child.unsharedBytes, maximum: child.bytes))
                        .monospacedDigit()
                        .fixedSize()
                        .frame(minWidth: Column.size, alignment: .trailing)
                }
                .font(.callout)
                .padding(.leading, Column.childLeading)
                .padding(.trailing, Column.edge)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.03))
                .help(child.path)
            }
        }
        Divider()
            .padding(.leading, Column.edge)
    }
}

extension StorageKind {
    var color: Color {
        switch self {
        case .cleanable: .green
        case .appData: .blue
        case .developerTools: .purple
        case .macOS: .gray
        case .unreadable: .brown
        case .userFiles: .teal
        }
    }
}
