import SwiftUI
import AppKit

@main
struct TuoYuCleanerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()
    @StateObject private var menuModel = MenuBarModel()
    @StateObject private var loc = LocalizationManager()

    init() {
        if CommandLine.arguments.contains("--selftest") {
            let t0 = Date()
            let junk = CleanScanner.scanJunk(includeDownloadsAndTrash: false)
            print("JUNK items=\(junk.count) total=\(human(junk.reduce(0) { $0 + $1.size }))")
            for item in junk.prefix(5) {
                print("  - [\(item.category)] \(item.url.lastPathComponent) \(human(item.size))")
            }
            let apps = CleanScanner.scanApps()
            print("APPS count=\(apps.count) total=\(human(apps.reduce(0) { $0 + $1.size }))")
            if let first = apps.first {
                print("  first: \(first.name) id=\(first.bundleID ?? "-") size=\(human(first.size))")
                let lo = CleanScanner.leftovers(for: first)
                print("  leftovers=\(lo.count) total=\(human(lo.reduce(0) { $0 + $1.size }))")
                for item in lo.prefix(5) {
                    print("    - [\(item.kind)] \(item.url.lastPathComponent) \(human(item.size))")
                }
            }
            // 去重与哈希自检（临时目录 fixture）
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("maccleaner-selftest-\(UUID().uuidString)")
            try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tmp) }
            let payload = Data(repeating: 0xAB, count: 2 * 1024 * 1024)
            let f1 = tmp.appendingPathComponent("a.bin")
            let f2 = tmp.appendingPathComponent("b.bin")
            let f3 = tmp.appendingPathComponent("c.bin")
            try? payload.write(to: f1)
            try? payload.write(to: f2)
            try? Data(repeating: 0xCD, count: 2 * 1024 * 1024).write(to: f3)
            let groups = CleanScanner.scanDuplicates(minBytes: 1024, roots: [tmp])
            print("DUPTEST groups=\(groups.count) files=\(groups.first?.files.count ?? 0) size=\(groups.first?.size ?? 0)")
            let tmpLarge = CleanScanner.scanLargeFiles(minBytes: 1024 * 1024, roots: [tmp])
            print("LARGETEST files=\(tmpLarge.count) total=\(human(tmpLarge.reduce(0) { $0 + $1.size }))")

            print(String(format: "selftest elapsed %.2fs", Date().timeIntervalSince(t0)))
            exit(0)
        }
        AppearanceMode.saved.apply()
    }

    var body: some Scene {
        WindowGroup(LocalizedStringKey(AppMeta.windowTitle), id: "main") {
            ContentView()
                .environmentObject(model)
                .environmentObject(loc)
                .frame(minWidth: 1000, minHeight: 660)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(menuModel)
                .environmentObject(loc)
        } label: {
            Image(nsImage: MenuBarIcon.image)
                .resizable()
                .interpolation(.high)
                .frame(width: 18, height: 18)
                .accessibilityLabel(loc.appName)
        }
        .menuBarExtraStyle(.window)
    }
}

enum SidebarTab: String, CaseIterable, Identifiable {
    case smart, junk, large, duplicates, apps

    var id: String { rawValue }

    func title(_ loc: LocalizationManager) -> String {
        switch self {
        case .smart: return loc.t("概览", "Overview")
        case .junk: return loc.t("系统垃圾", "System Junk")
        case .large: return loc.t("大文件", "Large Files")
        case .duplicates: return loc.t("重复文件", "Duplicates")
        case .apps: return loc.t("应用卸载", "Uninstaller")
        }
    }

    var icon: String {
        switch self {
        case .smart: return "sparkles"
        case .junk: return "trash"
        case .large: return "doc"
        case .duplicates: return "doc.on.doc"
        case .apps: return "square.grid.2x2"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var loc: LocalizationManager
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearanceMode") private var appearanceRaw = AppearanceMode.system.rawValue
    @State private var tab: SidebarTab = .smart

    private var appearance: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearanceRaw) ?? .system },
            set: { appearanceRaw = $0.rawValue }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(tab: $tab, appearance: appearance)
            Divider()
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case .smart:
                        SmartView(tab: $tab)
                    case .junk:
                        JunkView()
                    case .large:
                        LargeView()
                    case .duplicates:
                        DuplicatesView()
                    case .apps:
                        AppsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()
                Text(AppMeta.attribution)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 7)
            }
        }
        .tint(AppTheme.green)
        .overlay(alignment: .bottom) {
            if let msg = model.toast {
                Text(msg)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: AppTheme.cornerRadius))
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
                    .padding(.bottom, 22)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.toast)
        .alert(Text(loc.t("提示", "Notice")), isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button {
                model.alertMessage = nil
            } label: {
                Text(loc.t("好", "OK"))
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .onAppear {
            (AppearanceMode(rawValue: appearanceRaw) ?? .system).apply()
            AppIconLoader.apply(for: colorScheme)
            loc.applyToApp()
            DispatchQueue.main.async { loc.applyToApp() }
            if !model.didScan {
                model.didScan = true
                model.smartScan()
            }
        }
        .onChange(of: appearanceRaw) { _, _ in
            (AppearanceMode(rawValue: appearanceRaw) ?? .system).apply()
        }
        .onChange(of: colorScheme) { _, newValue in
            AppIconLoader.apply(for: newValue)
        }
        .onChange(of: loc.language) { _, _ in
            DispatchQueue.main.async { loc.applyToApp() }
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject var loc: LocalizationManager
    @Environment(\.colorScheme) private var colorScheme
    @Binding var tab: SidebarTab
    @Binding var appearance: AppearanceMode
    @State private var showThemeMenu = false
    @State private var showLanguageMenu = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                AppBrandIcon()
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.windowTitle)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(loc.otherName).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 14)

            ForEach(SidebarTab.allCases) { t in
                Button {
                    tab = t
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: t.icon).frame(width: 22)
                        Text(t.title(loc))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                            .fill(tab == t ? AppTheme.green : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))
                    .fontWeight(tab == t ? .bold : .regular)
                    .foregroundStyle(tab == t ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .focusEffectDisabled()
                .pointerCursor()
                .padding(.horizontal, 8)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(loc.t("主题", "Theme"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 52, alignment: .leading)
                    Button {
                        showThemeMenu.toggle()
                    } label: {
                        dropdownLabel(appearance.title(en: loc.isEnglish))
                    }
                    .buttonStyle(.plain)
                    .pointerCursor()
                    .popover(isPresented: $showThemeMenu, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Button {
                                    appearance = mode
                                    showThemeMenu = false
                                } label: {
                                    optionRow(
                                        title: mode.title(en: loc.isEnglish),
                                        selected: mode == appearance
                                    )
                                }
                                .buttonStyle(.plain)
                                .pointerCursor()
                            }
                        }
                        .padding(6)
                    }
                }
                HStack(spacing: 8) {
                    Text(loc.t("语言", "Language"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 52, alignment: .leading)
                    Button {
                        showLanguageMenu.toggle()
                    } label: {
                        dropdownLabel(loc.language.nativeTitle)
                    }
                    .buttonStyle(.plain)
                    .pointerCursor()
                    .popover(isPresented: $showLanguageMenu, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(AppLanguage.allCases) { lang in
                                Button {
                                    loc.language = lang
                                    showLanguageMenu = false
                                } label: {
                                    optionRow(
                                        title: lang.nativeTitle,
                                        selected: lang == loc.language
                                    )
                                }
                                .buttonStyle(.plain)
                                .pointerCursor()
                            }
                        }
                        .padding(6)
                    }
                }
                Text(loc.t(
                    "所有清理默认移入废纸篓，可随时恢复。\n“废纸篓”分类会永久删除。",
                    "Cleanups move items to the Trash and can be restored.\nItems in “Trash” are deleted permanently."
                ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
        .frame(width: 210)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private func dropdownLabel(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer(minLength: 2)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(AppTheme.green)
        }
        .padding(.horizontal, 8)
        .frame(width: 124, height: 24)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                .stroke(Color.secondary.opacity(0.28), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))
    }

    @ViewBuilder
    private func optionRow(title: String, selected: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(AppTheme.green)
                .opacity(selected ? 1 : 0)
                .frame(width: 12)
            Text(title)
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
        .frame(width: 120, alignment: .leading)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                .fill(selected ? AppTheme.green.opacity(0.16) : Color.clear)
        )
    }
}

struct SmartView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var loc: LocalizationManager
    @Binding var tab: SidebarTab

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .bottom) {
                    PageHeader(
                        title: loc.t("概览", "Overview"),
                        subtitle: loc.t("TuoYu Cleaner · 本地运行的 macOS 清理工具", "TuoYu Cleaner · Local macOS cleanup tool")
                    )
                    Spacer()
                    Button {
                        model.smartScan()
                    } label: {
                        Label(model.isScanning ? loc.t("扫描中…", "Scanning…") : loc.t("开始扫描", "Start Scan"), systemImage: "magnifyingglass")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .pointerCursor()
                    .disabled(model.isScanning)
                }

                if model.isScanning {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(model.scanProgress).foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 14) {
                    StatCard(
                        title: loc.t("系统垃圾", "System Junk"),
                        value: human(model.junkTotal),
                        subtitle: loc.t("\(model.junkItems.count) 项可清理", "\(model.junkItems.count) items to clean"),
                        icon: "trash.fill",
                        color: AppTheme.green
                    ) {
                        tab = .junk
                    }
                    StatCard(
                        title: loc.t("大文件", "Large Files"),
                        value: human(model.largeTotal),
                        subtitle: loc.t("\(model.largeFiles.count) 个文件", "\(model.largeFiles.count) files"),
                        icon: "doc.fill",
                        color: AppTheme.green
                    ) {
                        tab = .large
                    }
                    StatCard(
                        title: loc.t("重复文件", "Duplicates"),
                        value: human(model.duplicateWasted),
                        subtitle: model.dupGroups.isEmpty ? loc.t("尚未扫描", "Not scanned yet") : loc.t("\(model.dupGroups.count) 组", "\(model.dupGroups.count) groups"),
                        icon: "doc.on.doc.fill",
                        color: AppTheme.green
                    ) {
                        tab = .duplicates
                        if model.dupGroups.isEmpty && !model.isScanningDups {
                            model.startDupScan()
                        }
                    }
                    StatCard(
                        title: loc.t("已安装应用", "Installed Apps"),
                        value: "\(model.apps.count)",
                        subtitle: loc.t("可卸载并清理残留", "Uninstall and remove leftovers"),
                        icon: "square.grid.2x2.fill",
                        color: AppTheme.green
                    ) {
                        tab = .apps
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(loc.t("功能说明", "Features")).font(.headline)
                    Text(loc.t(
                        "• 系统垃圾：用户缓存、应用日志、崩溃报告、Xcode 派生数据、模拟器缓存、iOS 备份、旧下载与废纸篓。",
                        "• System Junk: user caches, app logs, crash reports, Xcode Derived Data, simulator caches, iOS backups, old downloads and Trash."
                    ))
                    Text(loc.t(
                        "• 大文件：查找 100 MB 以上的文件，可一键移到废纸篓。",
                        "• Large Files: find files over 100 MB and move them to the Trash in one click."
                    ))
                    Text(loc.t(
                        "• 重复文件：先按大小分组，再用 SHA-256 校验内容，默认保留每组中最早修改的文件。",
                        "• Duplicates: group by size and verify with SHA-256; the oldest file in each group is kept by default."
                    ))
                    Text(loc.t(
                        "• 应用卸载：列出 /Applications 与 ~/Applications 中的应用，并匹配 ~/Library 下关联的缓存、偏好设置、容器与支持文件。",
                        "• Uninstaller: lists apps in /Applications and ~/Applications and finds related caches, preferences, containers and support files in ~/Library."
                    ))
                    Text(loc.t(
                        "• 安全策略：默认只移入废纸篓；废纸篓分类与清空操作为永久删除，执行前会二次确认。",
                        "• Safety: cleanups move items to the Trash by default; emptying Trash is permanent and asks for confirmation."
                    ))
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text(loc.t("权限说明", "Permissions")).font(.headline)
                    Text(loc.t(
                        "扫描桌面、文稿、下载等受保护目录时，macOS 会弹出隐私授权提示。若某些目录扫描不到内容，可在“系统设置 → 隐私与安全性 → 完全磁盘访问权限”中为“托予净化”打开权限后重新扫描。",
                        "When scanning protected folders such as Desktop, Documents and Downloads, macOS shows a privacy prompt. If a folder cannot be scanned, enable “TuoYu Cleaner” under System Settings → Privacy & Security → Full Disk Access and scan again."
                    ))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
            }
            .padding(28)
        }
    }
}

struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.largeTitle.bold())
            Text(subtitle).foregroundStyle(.secondary)
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.title2).foregroundStyle(color)
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                    .stroke(Color.secondary.opacity(0.15))
            )
        }
        .buttonStyle(.plain)
        .pointerCursor()
    }
}

struct EmptyHint: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 38))
                .foregroundStyle(.secondary)
            Text(title).font(.title3.weight(.semibold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}

struct CheckRowToggle: View {
    let isOn: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        Toggle("", isOn: Binding(get: { isOn }, set: { onChange($0) }))
            .labelsHidden()
            .toggleStyle(.checkbox)
    }
}
