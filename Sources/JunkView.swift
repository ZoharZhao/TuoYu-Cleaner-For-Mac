import SwiftUI

struct JunkView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var loc: LocalizationManager
    @State private var showConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: loc.t("系统垃圾", "System Junk"),
                    subtitle: loc.t(
                        "共 \(human(model.junkTotal)) · 已选 \(model.selectedJunk.count) 项（\(human(model.selectedJunkSize))）",
                        "\(human(model.junkTotal)) total · \(model.selectedJunk.count) selected (\(human(model.selectedJunkSize)))"
                    )
                )
                Spacer()
                Button(loc.t("全选", "Select All")) {
                    model.selectedJunk = Set(model.junkItems.map { $0.id })
                }
                .pointerCursor()
                .disabled(model.junkItems.isEmpty)
                Button(loc.t("取消全选", "Deselect All")) {
                    model.selectedJunk.removeAll()
                }
                .pointerCursor()
                .disabled(model.junkItems.isEmpty)
                Button {
                    model.smartScan()
                } label: {
                    Label(loc.t("重新扫描", "Rescan"), systemImage: "arrow.clockwise")
                }
                .pointerCursor()
                .disabled(model.isScanning)
            }
            .padding(20)

            if model.junkItems.isEmpty {
                EmptyHint(
                    icon: model.isScanning ? "arrow.triangle.2.circlepath" : "checkmark.seal",
                    title: model.isScanning ? loc.t("正在扫描…", "Scanning…") : loc.t("没有发现可清理的项目", "Nothing to clean"),
                    message: model.isScanning
                        ? loc.t("请稍候", "Please wait")
                        : loc.t("系统看起来很干净，或需要授予完全磁盘访问权限后重新扫描。", "Your Mac looks clean, or Full Disk Access is needed to scan more locations.")
                )
            } else {
                List {
                    ForEach(JunkCategory.order, id: \.self) { cat in
                        let items = model.junkItems.filter { $0.category == cat }
                        if !items.isEmpty {
                            Section {
                                ForEach(items) { item in
                                    JunkRow(item: item)
                                }
                            } header: {
                                HStack {
                                    Text(loc.junkCategory(cat))
                                    Spacer()
                                    Text(human(items.reduce(0) { $0 + $1.size }))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            HStack {
                Text(loc.t(
                    "已选 \(model.selectedJunk.count) 项 · \(human(model.selectedJunkSize))",
                    "\(model.selectedJunk.count) selected · \(human(model.selectedJunkSize))"
                ))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    showConfirm = true
                } label: {
                    Label(loc.t("清理选中项", "Clean Selected"), systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .pointerCursor()
                .disabled(model.selectedJunk.isEmpty || model.isScanning)
            }
            .padding(16)
        }
        .alert(Text(loc.t("确认清理", "Confirm Cleanup")), isPresented: $showConfirm) {
            Button(role: .destructive) {
                model.cleanJunk()
            } label: {
                Text(loc.t("清理", "Clean"))
            }
            Button(role: .cancel) {} label: {
                Text(loc.t("取消", "Cancel"))
            }
        } message: {
            Text(loc.t(
                "将把 \(model.selectedJunk.count) 项（\(human(model.selectedJunkSize))）移到废纸篓；其中“废纸篓”分类的项目会被永久删除。",
                "\(model.selectedJunk.count) items (\(human(model.selectedJunkSize))) will be moved to the Trash; items in the Trash category will be deleted permanently."
            ))
        }
    }
}

struct JunkRow: View {
    @EnvironmentObject var model: AppModel
    let item: JunkItem

    var body: some View {
        HStack(spacing: 10) {
            CheckRowToggle(isOn: model.selectedJunk.contains(item.id)) { on in
                if on { model.selectedJunk.insert(item.id) } else { model.selectedJunk.remove(item.id) }
            }
            Image(systemName: item.permanent ? "trash" : "folder")
                .foregroundStyle(.secondary)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.url.lastPathComponent).lineLimit(1)
                Text(item.url.deletingLastPathComponent().path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Text(human(item.size)).monospacedDigit().foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
