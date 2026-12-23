import SwiftUI

struct JunkView: View {
    @EnvironmentObject var model: AppModel
    @State private var showConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: "系统垃圾",
                    subtitle: "共 \(human(model.junkTotal)) · 已选 \(model.selectedJunk.count) 项（\(human(model.selectedJunkSize))）"
                )
                Spacer()
                Button("全选") {
                    model.selectedJunk = Set(model.junkItems.map { $0.id })
                }
                .pointerCursor()
                .disabled(model.junkItems.isEmpty)
                Button("取消全选") {
                    model.selectedJunk.removeAll()
                }
                .pointerCursor()
                .disabled(model.junkItems.isEmpty)
                Button {
                    model.smartScan()
                } label: {
                    Label("重新扫描", systemImage: "arrow.clockwise")
                }
                .pointerCursor()
                .disabled(model.isScanning)
            }
            .padding(20)

            if model.junkItems.isEmpty {
                EmptyHint(
                    icon: model.isScanning ? "arrow.triangle.2.circlepath" : "checkmark.seal",
                    title: model.isScanning ? "正在扫描…" : "没有发现可清理的项目",
                    message: model.isScanning ? "请稍候" : "系统看起来很干净，或需要授予完全磁盘访问权限后重新扫描。"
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
                                    Text(cat)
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
                Text("已选 \(model.selectedJunk.count) 项 · \(human(model.selectedJunkSize))")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    showConfirm = true
                } label: {
                    Label("清理选中项", systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .pointerCursor()
                .disabled(model.selectedJunk.isEmpty || model.isScanning)
            }
            .padding(16)
        }
        .alert("确认清理", isPresented: $showConfirm) {
            Button("清理", role: .destructive) { model.cleanJunk() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将把 \(model.selectedJunk.count) 项（\(human(model.selectedJunkSize))）移到废纸篓；其中“废纸篓”分类的项目会被永久删除。")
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
