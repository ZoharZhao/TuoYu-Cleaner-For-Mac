import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var confirmedTerminate = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if confirmedTerminate { return .terminateNow }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.t("退出托予净化？", "Quit TuoYu Cleaner?")
        alert.informativeText = L10n.t("确定要退出托予净化吗？后台扫描与菜单栏监控将停止。", "Quit TuoYu Cleaner? Background scanning and menu bar monitoring will stop.")
        alert.addButton(withTitle: L10n.t("退出", "Quit"))
        alert.addButton(withTitle: L10n.t("取消", "Cancel"))
        NSApp.activate(ignoringOtherApps: true)

        if alert.runModal() == .alertFirstButtonReturn {
            confirmedTerminate = true
            return .terminateNow
        }
        return .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
