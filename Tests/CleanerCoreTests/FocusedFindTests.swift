import Darwin
import Foundation
import Testing
@testable import CleanerCore

/// 후보가 있을 수 있는 곳만 읽는 찾기가, 모두 읽고 고른 결과와 같은지 본다.
@Suite struct FocusedFindTests {
    /// 홈 안의 규칙만 쓴다. 홈 밖 위치(`/var/folders/…/T` 등)는 실제 시스템을 훑고, 테스트 폴더도 그 안에 있다.
    private func makeEngine(home: String) -> CleanupRuleEngine {
        let rules = [CleanupRule].defaults.filter { rule in
            switch rule.scope {
            case .location(let path), .contentsOf(let path, _), .nestedContentsOf(let path, _, _): !path.hasPrefix("/")
            case .project, .projectContents: true
            }
        }
        return CleanupRuleEngine(rules: rules, homeDirectory: home)
    }

    private func makeHome() throws -> Fixture {
        let fixture = try Fixture()
        // 프로젝트: 숨김 폴더와 앱 번들이 든 산출물도 크기가 온전해야 한다.
        try fixture.file("Projects/web/package.json", bytes: 10)
        try fixture.file("Projects/web/node_modules/.bin/tool", bytes: 20_000)
        try fixture.file("Projects/web/node_modules/a/index.js", bytes: 30_000)
        try fixture.file("Projects/ios/Package.swift", bytes: 10)
        try fixture.file("Projects/ios/.build/debug/App.app/App", bytes: 50_000)
        // 이름이 아니라 하위 폴더 구성으로 찾는 가상환경.
        try fixture.file("Projects/py/myenv/pyvenv.cfg", bytes: 10)
        try fixture.file("Projects/py/myenv/bin/python", bytes: 10_000)
        try fixture.file("Projects/py/myenv/lib/.hidden/module.py", bytes: 40_000)
        // 위치 규칙
        try fixture.file(".npm/_cacache/content/blob", bytes: 60_000)
        try fixture.file("Library/Caches/com.example.app/data", bytes: 70_000)
        try fixture.file("Library/Containers/com.example.app/Data/Library/Caches/data", bytes: 80_000)
        // 후보가 아닌 곳
        try fixture.file(".vscode/extensions/x/package.json", bytes: 10)
        try fixture.file(".vscode/extensions/x/node_modules/y/index.js", bytes: 90_000)
        try fixture.file("Library/Mail/message", bytes: 90_000)
        try fixture.file("Projects/ios/.git/objects/blob", bytes: 90_000)
        return fixture
    }

    @Test func matchesFullScan() async throws {
        let fixture = try makeHome()
        defer { fixture.remove() }
        let engine = makeEngine(home: fixture.root)
        let full = engine.evaluate(try await DiskScanner().scan(fixture.root), projectRoots: [fixture.root])
        let found = try await engine.find(projectRoots: [fixture.root])

        func summary(_ report: CleanupReport) -> [String: [Int64]] {
            Dictionary(uniqueKeysWithValues: report.candidates
                .filter { $0.path.hasPrefix(fixture.root) }
                .map { ($0.path, [$0.bytes, $0.unsharedBytes]) })
        }
        #expect(summary(found) == summary(full))
        #expect(summary(found).count == 6)
    }

    @Test func skipsFoldersThatCannotHoldCandidates() async throws {
        let fixture = try makeHome()
        defer { fixture.remove() }
        let engine = makeEngine(home: fixture.root)
        let visited = VisitedPaths()
        var scanner = DiskScanner()
        scanner.options.beforeReading = { visited.insert($0) }
        _ = try await engine.find(projectRoots: [fixture.path("Projects")], scanner: scanner)

        #expect(!visited.contains(fixture.path(".vscode")))
        #expect(!visited.contains(fixture.path("Library/Mail")))
        #expect(!visited.contains(fixture.path("Projects/ios/.git")))
        #expect(visited.contains(fixture.path("Projects/web/node_modules/.bin")))
    }

    /// 복제본 표시만 보고 재도, 파일마다 물은 값과 같아야 한다.
    @Test func measuresClonesLikeAskingEveryFile() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let original = try fixture.file("original", bytes: 200_000)
        try #require(clonefile(original, fixture.path("clone"), 0) == 0)
        try fixture.file("plain", bytes: 100_000)
        var info = stat()
        try #require(lstat(fixture.root, &info) == 0)

        func sizes(asksEvery: Bool) throws -> [String: Int64] {
            var entries: [DirectoryEntry] = []
            try DirectoryReader(asksEveryPrivateSize: asksEvery).read(path: fixture.root, device: info.st_dev, into: &entries)
            return Dictionary(uniqueKeysWithValues: entries.map { ($0.name, $0.unsharedBytes) })
        }
        let cheap = try sizes(asksEvery: false)
        #expect(cheap == (try sizes(asksEvery: true)))
        #expect(cheap["clone"] == 0)
        #expect(cheap["plain"] == fixture.allocatedBytes("plain"))
    }

    @Test func movesUnwritableRemovalsToTrashAfterAuthorization() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let path = try fixture.directory("locked/cache")
        fixture.setMode("locked", 0o555)
        let target = DeletionTarget(
            path: path, identity: FileIdentity(device: 0, fileID: 0), method: .remove, title: "캐시",
            allocatedBytes: 1, unsharedBytes: 1
        )
        let policy = DeletionPolicy.cleanup(homeDirectory: fixture.root)
        let strict = DeletionPlanner(policy: policy).plan([target])
        #expect(strict.items[0].blocker == .requiresAdministrator)
        let authorized = DeletionPlanner(policy: policy, authorizesTrash: true).plan([target])
        #expect(authorized.items[0].blocker == nil)
        #expect(authorized.items[0].target.method == .moveToTrash)
        #expect(authorized.items[0].warnings.contains(.requiresAuthorization))
    }
}

private final class VisitedPaths: @unchecked Sendable {
    private let lock = NSLock()
    private var paths: Set<String> = []
    func insert(_ path: String) { lock.withLock { _ = paths.insert(path) } }
    func contains(_ path: String) -> Bool { lock.withLock { paths.contains(path) } }
}
