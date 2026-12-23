import SwiftUI
import AppKit

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "日间"
        case .dark: return "夜间"
        }
    }

    func title(en: Bool) -> String {
        switch self {
        case .system: return en ? "System" : "跟随系统"
        case .light: return en ? "Light" : "日间"
        case .dark: return en ? "Dark" : "夜间"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    static var saved: AppearanceMode {
        let raw = UserDefaults.standard.string(forKey: "appearanceMode") ?? ""
        return AppearanceMode(rawValue: raw) ?? .system
    }

    func apply() {
        NSApplication.shared.appearance = nsAppearance
    }
}

enum AppIconLoader {
    private static var cache: [String: NSImage] = [:]

    static func image(for scheme: ColorScheme) -> NSImage {
        let name = scheme == .dark ? "AppIcon-Dark-1024" : "AppIcon-1024"
        if let cached = cache[name] { return cached }

        var loaded: NSImage?
        if let url = Bundle.main.url(forResource: name, withExtension: "png") {
            loaded = NSImage(contentsOf: url)
        }
        if loaded == nil {
            loaded = NSImage(named: name)
        }
        let img = loaded ?? NSApplication.shared.applicationIconImage ?? NSImage()
        cache[name] = img
        return img
    }

    /// 夜间模式使用黑底白标版本，Dock/切换器中的运行图标也随之切换
    static func apply(for scheme: ColorScheme) {
        NSApplication.shared.applicationIconImage = image(for: scheme)
    }
}

struct AppBrandIcon: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(nsImage: AppIconLoader.image(for: scheme))
            .resizable()
            .interpolation(.high)
            .frame(width: 40, height: 40)
    }
}

enum MenuBarIcon {
    /// 菜单栏图标：白底圆角应用图标（全彩、非模板），视觉尺寸与其他白底状态栏图标一致
    static let image: NSImage = {
        if let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            img.size = NSSize(width: 18, height: 18)
            return img
        }
        return NSImage(systemSymbolName: "sun.max.fill", accessibilityDescription: "托予净化") ?? NSImage()
    }()
}

struct PointerCursorModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .focusable(false)
            .focusEffectDisabled()
            .onHover { inside in
                if inside {
                    NSCursor.pointingHand.set()
                } else {
                    NSCursor.arrow.set()
                }
            }
    }
}

extension View {
    /// 鼠标移入时显示手型指针
    func pointerCursor() -> some View {
        modifier(PointerCursorModifier())
    }
}

enum AppMeta {
    static var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
    }

    static var appName: String {
        L10n.t("托予净化", "TuoYu Cleaner")
    }

    static var windowTitle: String {
        version.isEmpty ? appName : "\(appName) v\(version)"
    }

    static let attribution = "版权所有 © 2026 托予"
}

enum AppTheme {
    /// 托予图标的微信绿
    static let green = Color(red: 7.0 / 255.0, green: 193.0 / 255.0, blue: 96.0 / 255.0)
    /// 全局统一圆角弧度
    static let cornerRadius: CGFloat = 10
}
