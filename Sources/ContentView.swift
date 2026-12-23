import SwiftUI
import AppKit

@main
struct TuoYuCleanerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()
    @StateObject private var menuModel = MenuBarModel()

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
        WindowGroup("托予净化", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1000, minHeight: 660)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(menuModel)
        } label: {
            Image(nsImage: MenuBarIcon.image)
                .resizable()
                .interpolation(.high)
                .frame(width: 18, height: 18)
                .accessibilityLabel("托予净化")
        }
        .menuBarExtraStyle(.window)
    }
}

enum SidebarTab: String, CaseIterable, Identifiable {
    case smart, junk, large, duplicates, apps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .smart: return "概览"
        case .junk: return "系统垃圾"
        case .large: return "大文件"
        case .duplicates: return "重复文件"
        case .apps: return "应用卸载"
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
        }
        .overlay(alignment: .bottom) {
            if let msg = model.toast {
                Text(msg)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
                    .padding(.bottom, 22)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.toast)
        .alert("提示", isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("好", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .onAppear {
            (AppearanceMode(rawValue: appearanceRaw) ?? .system).apply()
            AppIconLoader.apply(for: colorScheme)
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
    }
}

struct SidebarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var tab: SidebarTab
    @Binding var appearance: AppearanceMode

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                AppBrandIcon()
                VStack(alignment: .leading, spacing: 2) {
                    Text("托予净化").font(.headline)
                    Text("TuoYu Cleaner").font(.caption).foregroundStyle(.secondary)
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
                        Text(t.title)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(tab == t ? Color.accentColor.opacity(0.15) : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8))
                    .fontWeight(tab == t ? .bold : .regular)
                    .foregroundStyle(
                        tab == t
                            ? (colorScheme == .dark ? Color.white : Color.accentColor)
                            : Color.primary
                    )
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
                    Text("外观")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("外观", selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .pointerCursor()
                }
                Text("所有清理默认移入废纸篓，可随时恢复。\n“废纸篓”分类会永久删除。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .frame(width: 210)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct SmartView: View {
    @EnvironmentObject var model: AppModel
    @Binding var tab: SidebarTab

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .bottom) {
                    PageHeader(title: "概览", subtitle: "TuoYu Cleaner · 本地运行的 macOS 清理工具")
                    Spacer()
                    Button {
                        model.smartScan()
                    } label: {
                        Label(model.isScanning ? "扫描中…" : "开始扫描", systemImage: "magnifyingglass")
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
                    StatCard(title: "系统垃圾", value: human(model.junkTotal), subtitle: "\(model.junkItems.count) 项可清理", icon: "trash.fill", color: .orange) {
                        tab = .junk
                    }
                    StatCard(title: "大文件", value: human(model.largeTotal), subtitle: "\(model.largeFiles.count) 个文件", icon: "doc.fill", color: .blue) {
                        tab = .large
                    }
                    StatCard(title: "重复文件", value: human(model.duplicateWasted), subtitle: model.dupGroups.isEmpty ? "尚未扫描" : "\(model.dupGroups.count) 组", icon: "doc.on.doc.fill", color: .purple) {
                        tab = .duplicates
                        if model.dupGroups.isEmpty && !model.isScanningDups {
                            model.startDupScan()
                        }
                    }
                    StatCard(title: "已安装应用", value: "\(model.apps.count)", subtitle: "可卸载并清理残留", icon: "square.grid.2x2.fill", color: .green) {
                        tab = .apps
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("功能说明").font(.headline)
                    Text("• 系统垃圾：用户缓存、应用日志、崩溃报告、Xcode 派生数据、模拟器缓存、iOS 备份、旧下载与废纸篓。")
                    Text("• 大文件：查找 100 MB 以上的文件，可一键移到废纸篓。")
                    Text("• 重复文件：先按大小分组，再用 SHA-256 校验内容，默认保留每组中最早修改的文件。")
                    Text("• 应用卸载：列出 /Applications 与 ~/Applications 中的应用，并匹配 ~/Library 下关联的缓存、偏好设置、容器与支持文件。")
                    Text("• 安全策略：默认只移入废纸篓；废纸篓分类与清空操作为永久删除，执行前会二次确认。")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )

                VStack(alignment: .leading, spacing: 8) {
                    Text("权限说明").font(.headline)
                    Text("扫描桌面、文稿、下载等受保护目录时，macOS 会弹出隐私授权提示。若某些目录扫描不到内容，可在“系统设置 → 隐私与安全性 → 完全磁盘访问权限”中为“托予净化”打开权限后重新扫描。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 12)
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
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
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
