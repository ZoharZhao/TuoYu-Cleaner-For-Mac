import SwiftUI
import AppKit

struct AppsView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var loc: LocalizationManager
    @State private var search = ""
    @State private var showConfirm = false

    private var filteredApps: [AppInfo] {
        let q = search.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return model.apps }
        return model.apps.filter {
            $0.name.localizedCaseInsensitiveContains(q) ||
            ($0.bundleID ?? "").localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: loc.t("应用卸载", "Uninstaller"),
                    subtitle: loc.t("卸载应用并清理关联的缓存、偏好设置与残留文件", "Uninstall apps and remove related caches, preferences and leftovers")
                )
                Spacer()
                Button {
                    model.refreshApps()
                } label: {
                    Label(loc.t("重新扫描", "Rescan"), systemImage: "arrow.clockwise")
                }
                .pointerCursor()
                .disabled(model.isScanning)
            }
            .padding(20)

            HSplitView {
                VStack(spacing: 0) {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField(loc.t("搜索应用", "Search apps"), text: $search)
                            .textFieldStyle(.plain)
                    }
                    .padding(8)
                    Divider()
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(filteredApps) { app in
                                AppListRow(app: app)
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                    }
                }
                .frame(minWidth: 300, idealWidth: 340, maxWidth: 420)

                Group {
                    if let app = model.selectedApp {
                        appDetail(app)
                    } else {
                        EmptyHint(
                            icon: "square.grid.2x2",
                            title: loc.t("选择一个应用", "Select an App"),
                            message: loc.t("从左侧选择应用查看其关联文件。", "Choose an app on the left to view its related files.")
                        )
                    }
                }
                .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: model.selectedApp) { _, newValue in
            model.appDidChange(newValue)
        }
        .alert(Text(loc.t("确认卸载", "Confirm Uninstall")), isPresented: $showConfirm) {
            Button(role: .destructive) {
                model.uninstallSelectedApp()
            } label: {
                Text(loc.t("卸载", "Uninstall"))
            }
            Button(role: .cancel) {} label: {
                Text(loc.t("取消", "Cancel"))
            }
        } message: {
            if let app = model.selectedApp {
                Text(loc.t(
                    "“\(app.name)” 及其选中的 \(model.selectedLeftovers.count) 项残留文件将被移到废纸篓。",
                    "“\(app.name)” and \(model.selectedLeftovers.count) selected leftover files will be moved to the Trash."
                ))
            }
        }
    }

    @ViewBuilder
    private func appDetail(_ app: AppInfo) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 16) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                        .resizable()
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name).font(.title2.bold())
                        Text(loc.t(
                            "版本 \(app.version.isEmpty ? loc.t("未知", "Unknown") : app.version) · \(human(app.size))",
                            "Version \(app.version.isEmpty ? loc.t("未知", "Unknown") : app.version) · \(human(app.size))"
                        ))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Text(app.bundleID ?? loc.t("无 Bundle ID", "No Bundle ID"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    Spacer()
                }

                HStack {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([app.url])
                    } label: {
                        Label(loc.t("在 Finder 中显示", "Reveal in Finder"), systemImage: "folder")
                    }
                    .pointerCursor()
                    Button {
                        NSWorkspace.shared.open(app.url)
                    } label: {
                        Label(loc.t("打开应用", "Open App"), systemImage: "play.circle")
                    }
                    .pointerCursor()
                }

                Divider()

                HStack {
                    Text(loc.t("关联残留文件", "Related Leftover Files")).font(.headline)
                    Spacer()
                    Text(loc.t(
                        "已选 \(model.selectedLeftovers.count) 项 · \(human(model.leftoverSelectedSize))",
                        "\(model.selectedLeftovers.count) selected · \(human(model.leftoverSelectedSize))"
                    ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if model.leftovers.isEmpty {
                    Text(loc.t("未发现关联残留文件，或正在分析…", "No related leftover files found, or still analyzing…"))
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(model.leftovers) { item in
                            HStack(spacing: 10) {
                                CheckRowToggle(isOn: model.selectedLeftovers.contains(item.url)) { on in
                                    if on { model.selectedLeftovers.insert(item.url) } else { model.selectedLeftovers.remove(item.url) }
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.url.lastPathComponent).lineLimit(1)
                                    Text(loc.leftoverKind(item.kind) + " · " + item.url.deletingLastPathComponent().path)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer()
                                Text(human(item.size))
                                    .monospacedDigit()
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
                }

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        showConfirm = true
                    } label: {
                        Label(loc.t("卸载应用及所选残留", "Uninstall App and Selected Leftovers"), systemImage: "trash")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                    .pointerCursor()
                    .disabled(model.isScanning)
                }
            }
            .padding(20)
        }
    }
}


struct AppListRow: View {
    @EnvironmentObject var model: AppModel
    let app: AppInfo
    @State private var hovering = false

    private var selected: Bool {
        model.selectedApp?.id == app.id
    }

    var body: some View {
        Button {
            model.selectedApp = app
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                    .resizable()
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .lineLimit(1)
                    Text(app.bundleID ?? "—")
                        .font(.caption2)
                        .foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(human(app.size))
                    .font(.caption)
                    .foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
                    .monospacedDigit()
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                    .fill(selected ? AppTheme.green : (hovering ? AppTheme.green.opacity(0.12) : Color.clear))
            )
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .onHover { hovering = $0 }
    }
}
