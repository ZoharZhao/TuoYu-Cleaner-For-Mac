import Foundation
import AppKit
import Combine

final class AppModel: ObservableObject {

    // Junk
    @Published var junkItems: [JunkItem] = []
    @Published var selectedJunk: Set<UUID> = []

    // Large files
    @Published var largeFiles: [LargeFile] = []
    @Published var selectedLarge: Set<URL> = []

    // Duplicates
    @Published var dupGroups: [DupGroup] = []
    @Published var selectedDups: Set<URL> = []
    @Published var isScanningDups = false
    @Published var dupProgress = ""

    // Apps
    @Published var apps: [AppInfo] = []
    @Published var selectedApp: AppInfo?
    @Published var leftovers: [LeftoverItem] = []
    @Published var selectedLeftovers: Set<URL> = []

    // Global
    @Published var isScanning = false
    @Published var scanProgress = ""
    @Published var alertMessage: String?
    @Published var toast: String?
    @Published var didScan = false

    private var toastToken = 0

    // MARK: - Computed totals

    var junkTotal: Int64 {
        junkItems.reduce(0) { $0 + $1.size }
    }

    var selectedJunkSize: Int64 {
        junkItems.filter { selectedJunk.contains($0.id) }.reduce(0) { $0 + $1.size }
    }

    var largeTotal: Int64 {
        largeFiles.reduce(0) { $0 + $1.size }
    }

    var selectedLargeSize: Int64 {
        largeFiles.filter { selectedLarge.contains($0.url) }.reduce(0) { $0 + $1.size }
    }

    var duplicateWasted: Int64 {
        dupGroups.reduce(0) { $0 + $1.wasted }
    }

    var selectedDupSize: Int64 {
        var total: Int64 = 0
        for g in dupGroups {
            for f in g.files where selectedDups.contains(f) {
                total += g.size
            }
        }
        return total
    }

    var leftoverSelectedSize: Int64 {
        leftovers.filter { selectedLeftovers.contains($0.url) }.reduce(0) { $0 + $1.size }
    }

    // MARK: - Scanning

    func smartScan() {
        guard !isScanning else { return }
        isScanning = true
        scanProgress = L10n.t("正在扫描系统垃圾…", "Scanning system junk…")
        DispatchQueue.global(qos: .userInitiated).async {
            // 分阶段发布结果，避免某个目录等待授权时界面一直为空
            let junk = CleanScanner.scanJunk()
            DispatchQueue.main.async {
                self.junkItems = junk
                self.selectedJunk = Set(junk.filter { $0.defaultSelected }.map { $0.id })
                self.scanProgress = L10n.t("正在查找大文件…", "Looking for large files…")
            }

            let large = CleanScanner.scanLargeFiles()
            DispatchQueue.main.async {
                self.largeFiles = large
                self.selectedLarge = []
                self.scanProgress = L10n.t("正在扫描已安装应用…", "Scanning installed apps…")
            }

            let apps = CleanScanner.scanApps()
            DispatchQueue.main.async {
                self.apps = apps
                self.isScanning = false
                self.scanProgress = ""
            }
        }
    }

    func refreshLarge() {
        guard !isScanning else { return }
        isScanning = true
        scanProgress = L10n.t("正在查找大文件…", "Looking for large files…")
        DispatchQueue.global(qos: .userInitiated).async {
            let large = CleanScanner.scanLargeFiles()
            DispatchQueue.main.async {
                self.largeFiles = large
                self.selectedLarge = []
                self.isScanning = false
                self.scanProgress = ""
            }
        }
    }

    func refreshApps() {
        guard !isScanning else { return }
        isScanning = true
        scanProgress = L10n.t("正在扫描已安装应用…", "Scanning installed apps…")
        DispatchQueue.global(qos: .userInitiated).async {
            let apps = CleanScanner.scanApps()
            DispatchQueue.main.async {
                self.apps = apps
                self.isScanning = false
                self.scanProgress = ""
            }
        }
    }

    func startDupScan() {
        guard !isScanningDups, !isScanning else { return }
        isScanningDups = true
        dupGroups = []
        selectedDups = []
        dupProgress = L10n.t("正在收集文件…", "Collecting files…")
        DispatchQueue.global(qos: .userInitiated).async {
            let groups = CleanScanner.scanDuplicates { msg in
                DispatchQueue.main.async { self.dupProgress = msg }
            }
            DispatchQueue.main.async {
                self.dupGroups = groups
                var preselect = Set<URL>()
                for g in groups {
                    for u in g.files.dropFirst() { preselect.insert(u) }
                }
                self.selectedDups = preselect
                self.isScanningDups = false
                self.dupProgress = ""
            }
        }
    }

    // MARK: - Cleaning

    func cleanJunk() {
        let items = junkItems.filter { selectedJunk.contains($0.id) }
        guard !items.isEmpty else { return }
        let pairs = items.map { ($0.url, $0.permanent) }
        DispatchQueue.global(qos: .userInitiated).async {
            var removed = Set<URL>()
            var failed = 0
            let fm = FileManager.default
            for (url, permanent) in pairs {
                do {
                    if permanent {
                        try fm.removeItem(at: url)
                    } else {
                        try fm.trashItem(at: url, resultingItemURL: nil)
                    }
                    removed.insert(url)
                } catch {
                    failed += 1
                }
            }
            DispatchQueue.main.async {
                self.junkItems.removeAll { removed.contains($0.url) }
                let ids = Set(self.junkItems.map { $0.id })
                self.selectedJunk = self.selectedJunk.intersection(ids)
                let bytes = items.filter { removed.contains($0.url) }.reduce(Int64(0)) { $0 + $1.size }
                var msg = L10n.t("已清理 \(removed.count) 项，释放 \(human(bytes))", "Cleaned \(removed.count) items, freed \(human(bytes))")
                if failed > 0 { msg += L10n.t("，\(failed) 项失败", ", \(failed) failed") }
                self.showToast(msg)
            }
        }
    }

    func cleanLarge() {
        let urls = largeFiles.filter { selectedLarge.contains($0.url) }.map { $0.url }
        guard !urls.isEmpty else { return }
        let bytes = selectedLargeSize
        DispatchQueue.global(qos: .userInitiated).async {
            var removed = Set<URL>()
            var failed = 0
            let fm = FileManager.default
            for url in urls {
                do {
                    try fm.trashItem(at: url, resultingItemURL: nil)
                    removed.insert(url)
                } catch {
                    failed += 1
                }
            }
            DispatchQueue.main.async {
                self.largeFiles.removeAll { removed.contains($0.url) }
                self.selectedLarge.subtract(removed)
                var msg = L10n.t("已移除 \(removed.count) 个文件，释放 \(human(bytes))", "Removed \(removed.count) files, freed \(human(bytes))")
                if failed > 0 { msg += L10n.t("，\(failed) 个失败", ", \(failed) failed") }
                self.showToast(msg)
            }
        }
    }

    func cleanDups() {
        let urls = dupGroups.flatMap { $0.files }.filter { selectedDups.contains($0) }
        guard !urls.isEmpty else { return }
        let bytes = selectedDupSize
        DispatchQueue.global(qos: .userInitiated).async {
            var removed = Set<URL>()
            var failed = 0
            let fm = FileManager.default
            for u in urls {
                do {
                    try fm.trashItem(at: u, resultingItemURL: nil)
                    removed.insert(u)
                } catch {
                    failed += 1
                }
            }
            DispatchQueue.main.async {
                self.dupGroups = self.dupGroups.compactMap { g in
                    let remain = g.files.filter { !removed.contains($0) }
                    guard remain.count > 1 else { return nil }
                    return DupGroup(size: g.size, files: remain)
                }
                self.selectedDups.subtract(removed)
                var msg = L10n.t("已移除 \(removed.count) 个副本，释放 \(human(bytes))", "Removed \(removed.count) duplicates, freed \(human(bytes))")
                if failed > 0 { msg += L10n.t("，\(failed) 个失败", ", \(failed) failed") }
                self.showToast(msg)
            }
        }
    }

    // MARK: - Apps

    func appDidChange(_ app: AppInfo?) {
        leftovers = []
        selectedLeftovers = []
        guard let app = app else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let items = CleanScanner.leftovers(for: app)
            DispatchQueue.main.async {
                guard self.selectedApp?.id == app.id else { return }
                self.leftovers = items
                self.selectedLeftovers = Set(items.filter { $0.recommended }.map { $0.url })
            }
        }
    }

    func uninstallSelectedApp() {
        guard let app = selectedApp else { return }
        if let bid = app.bundleID, !bid.isEmpty {
            let running = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == bid }
            if running {
                alertMessage = L10n.t("“\(app.name)” 正在运行，请先退出后再卸载。", "“\(app.name)” is running. Quit it before uninstalling.")
                return
            }
        }
        let lefts = leftovers.filter { selectedLeftovers.contains($0.url) }.map { $0.url }
        let all = [app.url] + lefts
        DispatchQueue.global(qos: .userInitiated).async {
            var removedCount = 0
            var failed = 0
            let fm = FileManager.default
            for u in all {
                do {
                    try fm.trashItem(at: u, resultingItemURL: nil)
                    removedCount += 1
                } catch {
                    failed += 1
                }
            }
            DispatchQueue.main.async {
                if removedCount == 0 {
                    self.alertMessage = L10n.t("未能卸载 “\(app.name)”，请检查权限或确认应用已退出。", "Couldn’t uninstall “\(app.name)”. Check permissions or make sure the app has quit.")
                    return
                }
                if self.selectedApp?.id == app.id {
                    self.selectedApp = nil
                    self.leftovers = []
                    self.selectedLeftovers = []
                }
                self.apps.removeAll { $0.id == app.id }
                var msg = L10n.t("已卸载 “\(app.name)”", "Uninstalled “\(app.name)”")
                if failed > 0 { msg += L10n.t("（\(failed) 项未能移除）", " (\(failed) couldn’t be removed)") }
                self.showToast(msg)
            }
        }
    }

    // MARK: - Toast

    func showToast(_ text: String) {
        toastToken += 1
        let token = toastToken
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            guard let self = self else { return }
            if token == self.toastToken { self.toast = nil }
        }
    }
}
