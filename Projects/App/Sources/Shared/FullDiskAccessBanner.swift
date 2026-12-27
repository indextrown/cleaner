import SwiftUI

/// 전체 디스크 접근 권한이 없을 때 파일 화면 위에 보여 주는 안내.
struct FullDiskAccessBanner: View {
    let recheck: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "lock.shield")
                    .foregroundStyle(.orange)
                Text("전체 디스크 접근 권한이 없어 데스크탑·문서·다운로드와 다른 앱의 데이터는 건너뜁니다.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                Button("시스템 설정 열기") { Finder.openFullDiskAccessSettings() }
                Button("다시 확인", action: recheck)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            // 안전 영역까지 칠하면 색이 제목 줄과 사이드바로 번진다.
            .background(Color.orange.opacity(0.08), ignoresSafeAreaEdges: [])
            Divider()
        }
    }
}
