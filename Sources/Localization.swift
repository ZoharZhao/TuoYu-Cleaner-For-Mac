import Foundation
import SwiftUI
import AppKit
import Combine

enum AppLanguage: String, CaseIterable, Identifiable {
    case zh
    case en

    var id: String { rawValue }

    /// 语言名称始终用该语言自身显示，方便识别
    var nativeTitle: String {
        self == .zh ? "中文" : "English"
    }
}

enum L10n {
    static var isEnglish: Bool {
        UserDefaults.standard.string(forKey: "appLanguage") == AppLanguage.en.rawValue
    }

    static func t(_ zh: String, _ en: String) -> String {
        isEnglish ? en : zh
    }

    private static let categoryMap: [String: String] = [
        "用户缓存": "User Caches",
        "应用日志": "App Logs",
        "崩溃报告": "Crash Reports",
        "Xcode 派生数据": "Xcode Derived Data",
        "模拟器缓存": "Simulator Caches",
        "iOS 设备备份": "iOS Device Backups",
        "旧下载 (>90天)": "Old Downloads (>90 days)",
        "废纸篓": "Trash",
    ]

    static func category(_ key: String, english: Bool) -> String {
        guard english else { return key }
        return categoryMap[key] ?? key
    }

    private static let leftoverKindMap: [String: String] = [
        "支持文件": "Support files",
        "缓存": "Caches",
        "偏好设置": "Preferences",
        "窗口状态": "Window state",
        "日志": "Logs",
        "沙盒数据": "Sandbox data",
        "脚本": "Scripts",
        "网络存储": "Network storage",
        "WebKit 数据": "WebKit data",
        "启动代理": "Launch agents",
    ]

    static func leftoverKind(_ key: String, english: Bool) -> String {
        guard english else { return key }
        return leftoverKindMap[key] ?? key
    }
}

final class LocalizationManager: ObservableObject {
    @Published var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            UserDefaults.standard.set(language.rawValue, forKey: "appLanguage")
            syncSystemLanguage()
            applyToApp()
        }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: "appLanguage") ?? AppLanguage.zh.rawValue
        language = AppLanguage(rawValue: raw) ?? .zh
        syncSystemLanguage()
    }

    /// 同步给系统，让下一次启动时系统提供的菜单项（File/Edit/View/Window/Help 等）也与所选语言一致
    private func syncSystemLanguage() {
        let code = language == .zh ? "zh-Hans" : "en"
        UserDefaults.standard.set([code], forKey: "AppleLanguages")
    }

    var isEnglish: Bool { language == .en }

    func t(_ zh: String, _ en: String) -> String {
        isEnglish ? en : zh
    }

    var appName: String { t("托予净化", "TuoYu Cleaner") }
    var otherName: String { t("TuoYu Cleaner", "托予净化") }

    var windowTitle: String {
        let v = AppMeta.version
        return v.isEmpty ? appName : "\(appName) v\(v)"
    }

    func junkCategory(_ key: String) -> String {
        L10n.category(key, english: isEnglish)
    }

    func leftoverKind(_ key: String) -> String {
        L10n.leftoverKind(key, english: isEnglish)
    }

    /// 把当前语言应用到系统层可见的名称：主菜单里的 App 名称、主窗口标题
    func applyToApp() {
        applyNames()
        // SwiftUI/AppKit 会在启动后重建主菜单；补几次延迟刷新确保 App 菜单名称生效
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in self?.applyNames() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.applyNames() }
    }

    private func applyNames() {
        if let menu = NSApp.mainMenu, let first = menu.items.first {
            first.title = appName
            first.submenu?.title = appName
        }
        for window in NSApp.windows where window.styleMask.contains(.titled) {
            if window.title.hasPrefix("托予净化") || window.title.hasPrefix("TuoYu Cleaner") {
                window.title = windowTitle
            }
        }
    }
}
