import SwiftUI
import AppKit

struct AppsView: View {
    @EnvironmentObject var model: AppModel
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
                PageHeader(title: "应用卸载", subtitle: "卸载应用并清理关联的缓存、偏好设置与残留文件")
                Spacer()
                Button {
                    model.refreshApps()
                } label: {
                    Label("重新扫描", systemImage: "arrow.clockwise")
                }
                .pointerCursor()
                .disabled(model.isScanning)
            }
            .padding(20)

            HSplitView {
                VStack(spacing: 0) {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索应用", text: $search)
                            .textFieldStyle(.plain)
                    }
                    .padding(8)
                    Divider()
                    List(selection: $model.selectedApp) {
                        ForEach(filteredApps) { app in
                            HStack(spacing: 10) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                                    .resizable()
                                    .frame(width: 28, height: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(app.name).lineLimit(1)
                                    Text(app.bundleID ?? "—")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(human(app.size))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .padding(.vertical, 3)
                            .tag(app)
                            .pointerCursor()
                        }
                    }
                }
                .frame(minWidth: 300, idealWidth: 340, maxWidth: 420)

                Group {
                    if let app = model.selectedApp {
                        appDetail(app)
                    } else {
                        EmptyHint(icon: "square.grid.2x2", title: "选择一个应用", message: "从左侧选择应用查看其关联文件。")
                    }
                }
                .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: model.selectedApp) { _, newValue in
            model.appDidChange(newValue)
        }
        .alert("确认卸载", isPresented: $showConfirm) {
            Button("卸载", role: .destructive) { model.uninstallSelectedApp() }
            Button("取消", role: .cancel) {}
        } message: {
            if let app = model.selectedApp {
                Text("“\(app.name)” 及其选中的 \(model.selectedLeftovers.count) 项残留文件将被移到废纸篓。")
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
                        Text("版本 \(app.version.isEmpty ? "未知" : app.version) · \(human(app.size))")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Text(app.bundleID ?? "无 Bundle ID")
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
                        Label("在 Finder 中显示", systemImage: "folder")
                    }
                    .pointerCursor()
                    Button {
                        NSWorkspace.shared.open(app.url)
                    } label: {
                        Label("打开应用", systemImage: "play.circle")
                    }
                    .pointerCursor()
                }

                Divider()

                HStack {
                    Text("关联残留文件").font(.headline)
                    Spacer()
                    Text("已选 \(model.selectedLeftovers.count) 项 · \(human(model.leftoverSelectedSize))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if model.leftovers.isEmpty {
                    Text("未发现关联残留文件，或正在分析…")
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
                                    Text(item.kind + " · " + item.url.deletingLastPathComponent().path)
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
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
                }

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        showConfirm = true
                    } label: {
                        Label("卸载应用及所选残留", systemImage: "trash")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .pointerCursor()
                    .disabled(model.isScanning)
                }
            }
            .padding(20)
        }
    }
}
