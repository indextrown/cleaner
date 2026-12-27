/// 정리 후보가 있을 수 있는 폴더만 고르는 지도.
///
/// 홈에는 폴더가 수십만 개 있지만 후보는 정해진 위치(`~/.npm/_cacache` 등)와 프로젝트 안의 정해진 이름(`node_modules` 등)에만
/// 있다. 스캐너가 이 지도를 보고 나머지 가지에는 들어가지 않는다. `CleanupRuleEngine`이 규칙에서 만들고, 어디까지
/// 들어갈지는 엔진이 후보를 찾는 기준과 같아야 한다.
struct ScanFocus: Sendable {
    /// 폴더를 얼마나 읽을지.
    enum Depth: Sendable {
        /// 후보이거나 후보 안쪽이라 모두 읽고 크기를 잰다.
        case everything
        /// 프로젝트 폴더 안쪽. 산출물 이름을 찾으며 내려간다.
        case projects
        /// 정해진 위치로 가는 길목. 그 위치로 이어지는 폴더에만 들어간다.
        case passage
    }

    private let everything: Set<String>
    private let projects: Set<String>
    private let passages: Set<String>
    private let artifactNames: Set<String>
    private let contentRequirements: [Set<String>]
    private let protectedPaths: Set<String>

    init(
        everything: Set<String>,
        projects: Set<String>,
        artifactNames: Set<String>,
        contentRequirements: [Set<String>],
        protectedPaths: Set<String>
    ) {
        self.everything = everything
        self.projects = projects
        self.artifactNames = artifactNames
        self.contentRequirements = contentRequirements
        self.protectedPaths = protectedPaths
        var passages = Set<String>()
        for path in everything.union(projects) {
            var parent = path[...]
            while let slash = parent.lastIndex(of: "/"), slash != parent.startIndex {
                parent = parent[..<slash]
                // 이미 넣은 길목이면 그 위도 모두 들어 있다.
                guard passages.insert(String(parent)).inserted else { break }
            }
        }
        self.passages = passages
    }

    func depth(ofRoot path: String) -> Depth {
        everything.contains(path) ? .everything : projects.contains(path) ? .projects : .passage
    }

    /// `parent` 깊이로 읽는 폴더의 하위 폴더를 얼마나 읽을지. 들어갈 필요가 없으면 nil.
    func depth(of name: String, path: String, in parent: Depth) -> Depth? {
        if parent == .everything || everything.contains(path) { return .everything }
        if parent == .projects, artifactNames.contains(name) { return .everything }
        if projects.contains(path) { return .projects }
        if parent == .projects, Self.isProjectFolder(name), !protectedPaths.contains(path) { return .projects }
        return passages.contains(path) ? .passage : nil
    }

    /// 하위 폴더 구성만으로 산출물일 수 있는 폴더인지. 예: `bin`과 `lib`가 함께 있으면 가상환경일 수 있다.
    func isArtifact(childDirectories names: some Sequence<String>) -> Bool {
        let names = Set(names)
        return contentRequirements.contains { $0.isSubset(of: names) }
    }

    // MARK: - 엔진과 함께 쓰는 기준

    /// 프로젝트가 들어 있지 않은 묶음 디렉터리. 앱 번들 안의 node_modules 같은 것을 건드리지 않게 한다.
    private static let bundleSuffixes = [
        ".app", ".framework", ".xcframework", ".bundle", ".xcarchive",
        ".xcodeproj", ".xcworkspace", ".playground", ".photoslibrary",
    ]

    /// 프로젝트를 찾으러 들어갈 폴더 이름인지. 숨김 폴더와 묶음 안에는 들어가지 않는다.
    static func isProjectFolder(_ name: String) -> Bool {
        !name.hasPrefix(".") && !bundleSuffixes.contains(where: name.hasSuffix)
    }

    /// 프로젝트 규칙으로 들어가지 않을 시스템·앱 데이터 위치. 데이터 볼륨 경로도 함께 돌려준다.
    static func protectedPaths(homeDirectory: String) -> Set<String> {
        let paths = [
            homeDirectory + "/Library", "/Library", "/System", "/Applications",
            "/private", "/usr", "/opt", "/bin", "/sbin", "/Volumes", "/cores",
        ]
        return Set(paths + paths.map { "/System/Volumes/Data" + $0 })
    }
}
