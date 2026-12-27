import Darwin

/// 볼륨에 APFS 스냅샷(Time Machine 로컬 스냅샷 등)이 있는지 본다.
///
/// 스냅샷이 있으면 복제본이 아닌 파일도 지웠을 때 바로 비워지지 않을 수 있어, 파일마다 공유 크기를 물어야 한다.
enum LocalSnapshots {
    private typealias ListFunction = @convention(c) (Int32, UnsafeMutableRawPointer, UnsafeMutableRawPointer, Int, UInt32) -> Int32

    /// `fs_snapshot_list(2)`. 공개 함수지만 `<sys/snapshot.h>`가 Swift의 Darwin 모듈에 들어 있지 않아 이름으로 찾는다.
    private static let list = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "fs_snapshot_list")
        .map { unsafeBitCast($0, to: ListFunction.self) }

    /// 확인하지 못하면 있는 것으로 본다. 느려질 뿐 크기는 틀리지 않는다.
    static func exist(on path: String) -> Bool {
        var volume = statfs()
        guard let list, statfs(path, &volume) == 0 else { return true }
        let mountPoint = withUnsafeBytes(of: volume.f_mntonname) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
        let fd = open(mountPoint, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { return true }
        defer { close(fd) }
        var request = attrlist()
        request.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        request.commonattr = ATTR_CMN_RETURNED_ATTRS | attrgroup_t(ATTR_CMN_NAME)
        return withUnsafeTemporaryAllocation(byteCount: 4096, alignment: 8) { buffer in
            list(fd, &request, buffer.baseAddress!, buffer.count, 0) != 0
        }
    }
}
