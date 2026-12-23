import Foundation
import CryptoKit

struct CleanScanner {

    static let fm = FileManager.default

    static var home: URL {
        fm.homeDirectoryForCurrentUser
    }

    // MARK: - Size helpers

    static func directorySize(_ url: URL) -> Int64 {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .totalFileAllocatedSizeKey,
            .fileSizeKey,
            .isSymbolicLinkKey,
        ]
        if !isDir.boolValue {
            guard let v = try? url.resourceValues(forKeys: keys) else { return 0 }
            if v.isSymbolicLink == true { return 0 }
            return Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
        }
        var total: Int64 = 0
        guard let en = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else { return 0 }
        while let u = en.nextObject() as? URL {
            guard let v = try? u.resourceValues(forKeys: keys) else { continue }
            if v.isSymbolicLink == true { continue }
            if v.isRegularFile == true {
                total += Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
            }
        }
        return total
    }

    static func listChildren(_ dir: URL) -> [URL] {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue else { return [] }
        guard let urls = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isSymbolicLinkKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        return urls.filter { u in
            let v = try? u.resourceValues(forKeys: [.isSymbolicLinkKey])
            return v?.isSymbolicLink != true
        }
    }

    // MARK: - Junk scan

    private struct JunkSpec {
        let category: String
        let root: URL
        let permanent: Bool
        let defaultSelected: Bool
        let ageDays: Int?
    }

    static func scanJunk(includeDownloadsAndTrash: Bool = true) -> [JunkItem] {
        let lib = home.appendingPathComponent("Library")
        var specs: [JunkSpec] = [
            JunkSpec(category: "用户缓存", root: lib.appendingPathComponent("Caches"), permanent: false, defaultSelected: true, ageDays: nil),
            JunkSpec(category: "应用日志", root: lib.appendingPathComponent("Logs"), permanent: false, defaultSelected: true, ageDays: nil),
            JunkSpec(category: "崩溃报告", root: lib.appendingPathComponent("Logs/DiagnosticReports"), permanent: false, defaultSelected: true, ageDays: nil),
            JunkSpec(category: "Xcode 派生数据", root: lib.appendingPathComponent("Developer/Xcode/DerivedData"), permanent: false, defaultSelected: true, ageDays: nil),
            JunkSpec(category: "模拟器缓存", root: lib.appendingPathComponent("Developer/CoreSimulator/Caches"), permanent: false, defaultSelected: true, ageDays: nil),
            JunkSpec(category: "iOS 设备备份", root: lib.appendingPathComponent("Application Support/MobileSync/Backup"), permanent: false, defaultSelected: false, ageDays: nil),
        ]
        if includeDownloadsAndTrash {
            specs.append(JunkSpec(category: "旧下载 (>90天)", root: home.appendingPathComponent("Downloads"), permanent: false, defaultSelected: false, ageDays: 90))
            specs.append(JunkSpec(category: "废纸篓", root: home.appendingPathComponent(".Trash"), permanent: true, defaultSelected: false, ageDays: nil))
        }

        var items: [JunkItem] = []
        let now = Date()
        for spec in specs {
            for child in listChildren(spec.root) {
                if let days = spec.ageDays {
                    let mod = (try? child.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                    guard let mod = mod, now.timeIntervalSince(mod) > Double(days) * 86400 else { continue }
                }
                let size = directorySize(child)
                guard size > 0 else { continue }
                items.append(JunkItem(
                    url: child,
                    size: size,
                    category: spec.category,
                    permanent: spec.permanent,
                    defaultSelected: spec.defaultSelected
                ))
            }
        }
        let order = JunkCategory.order
        items.sort { a, b in
            let ia = order.firstIndex(of: a.category) ?? 99
            let ib = order.firstIndex(of: b.category) ?? 99
            if ia != ib { return ia < ib }
            return a.size > b.size
        }
        return items
    }

    // MARK: - Large files

    static func scanLargeFiles(minBytes: Int64 = 100 * 1024 * 1024, roots: [URL]? = nil) -> [LargeFile] {
        let roots = roots ?? ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures"]
            .map { home.appendingPathComponent($0) }
        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .totalFileAllocatedSizeKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .isSymbolicLinkKey,
        ]
        var out: [LargeFile] = []
        for root in roots {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root.path, isDirectory: &isDir), isDir.boolValue else { continue }
            guard let en = fm.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }
            while let u = en.nextObject() as? URL {
                guard let v = try? u.resourceValues(forKeys: Set(keys)) else { continue }
                if v.isSymbolicLink == true { continue }
                guard v.isRegularFile == true else { continue }
                let size = Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
                if size >= minBytes {
                    out.append(LargeFile(url: u, size: size, modified: v.contentModificationDate ?? Date()))
                }
            }
        }
        return out.sorted { $0.size > $1.size }
    }

    // MARK: - Duplicates

    static func sha256(_ url: URL) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        var hasher = SHA256()
        while true {
            let chunk: Data?
            do {
                chunk = try fh.read(upToCount: 1 << 20)
            } catch {
                return nil
            }
            guard let d = chunk, !d.isEmpty else { break }
            hasher.update(data: d)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func scanDuplicates(
        minBytes: Int64 = 1_048_576,
        roots customRoots: [URL]? = nil,
        progress: @escaping (String) -> Void = { _ in }
    ) -> [DupGroup] {
        let roots = customRoots ?? ["Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures"]
            .map { home.appendingPathComponent($0) }
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey]
        var bySize: [Int64: [URL]] = [:]

        for root in roots {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root.path, isDirectory: &isDir), isDir.boolValue else { continue }
            guard let en = fm.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }
            while let u = en.nextObject() as? URL {
                guard let v = try? u.resourceValues(forKeys: Set(keys)) else { continue }
                if v.isSymbolicLink == true || v.isRegularFile != true { continue }
                let size = Int64(v.fileSize ?? 0)
                if size >= minBytes { bySize[size, default: []].append(u) }
            }
        }

        let candidates = bySize.filter { $0.value.count > 1 }
        let total = candidates.values.reduce(0) { $0 + $1.count }
        var done = 0
        var byHash: [String: [URL]] = [:]

        for (_, urls) in candidates {
            for u in urls {
                done += 1
                if done % 25 == 0 { progress(L10n.t("正在校验内容 \(done)/\(total)…", "Checking content \(done)/\(total)…")) }
                if let h = sha256(u) {
                    byHash[h, default: []].append(u)
                }
            }
        }
        progress(L10n.t("正在整理结果…", "Organizing results…"))

        var groups: [DupGroup] = []
        for (_, urls) in byHash where urls.count > 1 {
            let sorted = urls.sorted { lhs, rhs in
                let lm = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
                let rm = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
                if lm != rm { return lm < rm }
                return lhs.path < rhs.path
            }
            let size = Int64((try? sorted[0].resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
            groups.append(DupGroup(size: size, files: sorted))
        }
        return groups.sorted { $0.wasted > $1.wasted }
    }

    // MARK: - Applications

    static func scanApps() -> [AppInfo] {
        var apps: [AppInfo] = []
        let roots = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
        var seen = Set<String>()

        for root in roots {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root.path, isDirectory: &isDir), isDir.boolValue else { continue }
            guard let en = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }
            while let u = en.nextObject() as? URL {
                guard u.pathExtension.lowercased() == "app" else { continue }
                let path = u.standardizedFileURL.path
                guard seen.insert(path).inserted else { continue }

                var name = u.deletingPathExtension().lastPathComponent
                var bid: String?
                var version = ""
                let infoURL = u.appendingPathComponent("Contents/Info.plist")
                if let data = try? Data(contentsOf: infoURL),
                   let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] {
                    if let n = plist["CFBundleDisplayName"] as? String, !n.isEmpty {
                        name = n
                    } else if let n = plist["CFBundleName"] as? String, !n.isEmpty {
                        name = n
                    }
                    bid = plist["CFBundleIdentifier"] as? String
                    version = plist["CFBundleShortVersionString"] as? String ?? ""
                }
                let size = directorySize(u)
                apps.append(AppInfo(url: u, name: name, bundleID: bid, version: version, size: size))
            }
        }
        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func leftovers(for app: AppInfo) -> [LeftoverItem] {
        let lib = home.appendingPathComponent("Library")
        var found: [(URL, String, Bool)] = []
        var seen = Set<String>()

        func add(_ url: URL, kind: String, recommended: Bool) {
            let p = url.standardizedFileURL.path
            guard fm.fileExists(atPath: p), !seen.contains(p) else { return }
            seen.insert(p)
            found.append((url, kind, recommended))
        }

        if let bid = app.bundleID, !bid.isEmpty {
            let direct: [(String, String)] = [
                ("Application Support/\(bid)", "支持文件"),
                ("Caches/\(bid)", "缓存"),
                ("Preferences/\(bid).plist", "偏好设置"),
                ("Saved Application State/\(bid).savedState", "窗口状态"),
                ("Logs/\(bid)", "日志"),
                ("Containers/\(bid)", "沙盒数据"),
                ("Application Scripts/\(bid)", "脚本"),
                ("HTTPStorages/\(bid)", "网络存储"),
                ("WebKit/\(bid)", "WebKit 数据"),
                ("Cookies/\(bid).binarycookies", "Cookie"),
                ("LaunchAgents/\(bid).plist", "启动代理"),
            ]
            for (rel, kind) in direct {
                add(lib.appendingPathComponent(rel), kind: kind, recommended: true)
            }
        }

        if let agents = try? fm.contentsOfDirectory(
            at: lib.appendingPathComponent("LaunchAgents"),
            includingPropertiesForKeys: nil,
            options: []
        ) {
            let compactName = app.name.replacingOccurrences(of: " ", with: "")
            for a in agents {
                let base = a.lastPathComponent
                if let bid = app.bundleID, !bid.isEmpty, base.contains(bid) {
                    add(a, kind: "启动代理", recommended: true)
                } else if !compactName.isEmpty, base.localizedCaseInsensitiveContains(compactName) {
                    add(a, kind: "启动代理", recommended: false)
                }
            }
        }

        let nameDirs = ["Application Support", "Caches", "Logs", "Preferences", "Containers", "Saved Application State"]
        let names = Set([app.name, app.url.deletingPathExtension().lastPathComponent].map { $0.lowercased() })
        for d in nameDirs {
            let dir = lib.appendingPathComponent(d)
            guard let children = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for c in children {
                var stem = c.lastPathComponent
                if stem.hasSuffix(".plist") { stem = String(stem.dropLast(6)) }
                if stem.hasSuffix(".savedState") { stem = String(stem.dropLast(11)) }
                if names.contains(stem.lowercased()) {
                    add(c, kind: d, recommended: false)
                }
            }
        }

        var items: [LeftoverItem] = []
        for (url, kind, recommended) in found {
            items.append(LeftoverItem(url: url, size: directorySize(url), kind: kind, recommended: recommended))
        }
        return items.sorted { $0.size > $1.size }
    }
}
