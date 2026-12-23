import Foundation
import AppKit
import Combine

struct AppUsage: Identifiable {
    let id: pid_t
    let name: String
    let icon: NSImage
    let memory: UInt64
    let process: NSRunningApplication
}

final class MenuBarModel: ObservableObject {

    @Published var memoryUsed: UInt64 = 0
    @Published var memoryTotal: UInt64 = 0
    @Published var memoryCompressed: UInt64 = 0
    @Published var memoryPercent: Double = 0
    @Published var memoryHistory: [Double] = []
    @Published var pressureLevel: Int = 1
    @Published var diskFree: Int64 = 0
    @Published var diskTotal: Int64 = 0
    @Published var downSpeed: Double = 0
    @Published var upSpeed: Double = 0
    @Published var appUsages: [AppUsage] = []

    private var timer: Timer?
    private var lastNet: (rx: UInt64, tx: UInt64, time: TimeInterval)?
    private var tickCount = 0

    init() {}

    deinit {
        timer?.invalidate()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func start() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
    }

    func tick() {
        tickCount += 1

        let m = readMemorySnapshot()
        memoryTotal = m.total
        memoryUsed = m.used
        memoryCompressed = m.compressed
        pressureLevel = m.pressureLevel
        memoryPercent = m.total > 0 ? Double(m.used) / Double(m.total) * 100.0 : 0
        memoryHistory.append(memoryPercent)
        if memoryHistory.count > 60 {
            memoryHistory.removeFirst(memoryHistory.count - 60)
        }

        if tickCount % 3 == 1 {
            let d = readDiskSnapshot()
            diskTotal = d.total
            diskFree = d.free
        }

        let n = readNetworkCounters()
        let now = Date().timeIntervalSinceReferenceDate
        if let last = lastNet, n.rx >= last.rx, n.tx >= last.tx {
            let dt = max(now - last.time, 0.2)
            downSpeed = Double(n.rx - last.rx) / dt
            upSpeed = Double(n.tx - last.tx) / dt
        }
        lastNet = (n.rx, n.tx, now)

        if tickCount % 2 == 1 {
            refreshApps()
        }
    }

    func refreshNow() {
        tick()
    }

    func refreshApps() {
        let rssMap = runningAppMemory()
        var usages: [AppUsage] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy != .prohibited else { continue }
            guard let name = app.localizedName, !name.isEmpty else { continue }
            let pid = app.processIdentifier
            guard pid > 0, let mem = rssMap[pid] else { continue }
            let icon = app.icon ?? NSImage(named: NSImage.applicationIconName) ?? NSImage()
            usages.append(AppUsage(id: pid, name: name, icon: icon, memory: mem, process: app))
        }
        usages.sort { $0.memory > $1.memory }
        appUsages = usages
    }

    /// 确认框由界面层的 popconfirm 负责，这里只执行强制退出
    func forceQuit(_ usage: AppUsage) {
        let ok = usage.process.forceTerminate()
        if !ok {
            let err = NSAlert()
            err.alertStyle = .warning
            err.messageText = L10n.t("无法强制退出 “\(usage.name)”", "Couldn’t force quit “\(usage.name)”")
            err.informativeText = L10n.t("该进程可能已经退出，或当前账号没有权限。", "The process may have already quit, or you don’t have permission.")
            err.addButton(withTitle: L10n.t("好", "OK"))
            NSApp.activate(ignoringOtherApps: true)
            err.runModal()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.refreshApps()
        }
    }
}
