import SwiftUI
import AppKit

struct LargeView: View {
    @EnvironmentObject var model: AppModel
    @State private var showConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: "大文件",
                    subtitle: "大于 100 MB 的文件 · 共 \(model.largeFiles.count) 个（\(human(model.largeTotal))）"
                )
                Spacer()
                Button("全选") {
                    model.selectedLarge = Set(model.largeFiles.map { $0.url })
                }
                .pointerCursor()
                .disabled(model.largeFiles.isEmpty)
                Button("取消全选") {
                    model.selectedLarge.removeAll()
                }
                .pointerCursor()
                .disabled(model.largeFiles.isEmpty)
                Button {
                    model.refreshLarge()
                } label: {
                    Label("重新扫描", systemImage: "arrow.clockwise")
                }
                .pointerCursor()
                .disabled(model.isScanning)
            }
            .padding(20)

            if model.largeFiles.isEmpty {
                EmptyHint(
                    icon: "doc",
                    title: model.isScanning ? "正在扫描大文件…" : "没有发现大文件",
                    message: "只扫描桌面、文稿、下载、影片、音乐和图片目录，不进入应用程序包内部。"
                )
            } else {
                List {
                    ForEach(model.largeFiles) { file in
                        HStack(spacing: 10) {
                            CheckRowToggle(isOn: model.selectedLarge.contains(file.url)) { on in
                                if on { model.selectedLarge.insert(file.url) } else { model.selectedLarge.remove(file.url) }
                            }
                            Image(systemName: iconFor(file.url))
                                .foregroundStyle(.secondary)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(file.url.lastPathComponent).lineLimit(1)
                                Text(file.url.deletingLastPathComponent().path)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Text(dateString(file.modified))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(human(file.size))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Button {
                                NSWorkspace.shared.activateFileViewerSelecting([file.url])
                            } label: {
                                Image(systemName: "folder")
                            }
                            .buttonStyle(.borderless)
                            .pointerCursor()
                            .help("在 Finder 中显示")
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            HStack {
                Text("已选 \(model.selectedLarge.count) 个 · \(human(model.selectedLargeSize))")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    showConfirm = true
                } label: {
                    Label("移到废纸篓", systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .pointerCursor()
                .disabled(model.selectedLarge.isEmpty || model.isScanning)
            }
            .padding(16)
        }
        .alert("确认移除", isPresented: $showConfirm) {
            Button("移到废纸篓", role: .destructive) { model.cleanLarge() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将把 \(model.selectedLarge.count) 个文件（\(human(model.selectedLargeSize))）移到废纸篓。")
        }
    }
}
