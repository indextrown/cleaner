import SwiftUI

/// 설정 창(⌘,). 업데이트 방식과 앱 정보를 보여 준다.
struct SettingsView: View {
    let updater: Updater

    var body: some View {
        Form {
            Section("업데이트") {
                Picker("업데이트 방식", selection: Binding(get: { updater.mode }, set: { updater.select($0) })) {
                    ForEach(UpdateMode.allCases) { mode in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(mode.title)
                            Text(mode.detail)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()

                LabeledContent {
                    Button("지금 확인") { updater.check() }
                } label: {
                    if let date = updater.lastCheck {
                        Text("마지막 확인 \(date, format: .relative(presentation: .named))")
                    } else {
                        Text("아직 확인하지 않았습니다")
                    }
                }
                Text("지우거나 찾는 중이면 끝날 때까지 기다립니다. 인터넷은 새 버전을 확인하고 받을 때만 씁니다.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("정보") {
                LabeledContent("버전", value: Updater.currentVersion)
                LabeledContent("함께 쓴 오픈소스") {
                    Button("사용 조건 보기") {
                        if let url = Bundle.main.url(forResource: "Licenses", withExtension: "txt") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { updater.refresh() }
    }
}

/// 업데이트 안내 한 줄. 창 아래에 잠깐 뜬다.
struct UpdateNotice: View {
    let updater: Updater

    var body: some View {
        if let notice = updater.notice {
            Label(notice, systemImage: "arrow.down.circle")
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: .capsule)
                .padding(.bottom, 64)
        }
    }
}
