import SwiftUI
import AppKit

struct DuplicatesView: View {
    @EnvironmentObject var model: AppModel
    @State private var showConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: "重复文件",
                    subtitle: "按文件大小与 SHA-256 校验 · 共 \(model.dupGroups.count) 组，可释放 \(human(model.duplicateWasted))"
                )
                Spacer()
                Button {
                    model.startDupScan()
                } label: {
                    Label(model.isScanningDups ? "扫描中…" : "开始查找", systemImage: "magnifyingglass")
                }
                .pointerCursor()
                .disabled(model.isScanningDups || model.isScanning)
            }
            .padding(20)

            if model.isScanningDups {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(model.dupProgress.isEmpty ? "正在扫描…" : model.dupProgress)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.dupGroups.isEmpty {
                EmptyHint(
                    icon: "doc.on.doc",
                    title: "没有发现重复文件",
                    message: "点击“开始查找”扫描桌面、文稿、下载、影片、音乐和图片目录（至少 1 MB 的文件参与比对）。"
                )
            } else {
                List {
                    ForEach(model.dupGroups) { group in
                        Section {
                            ForEach(group.files, id: \.self) { url in
                                HStack(spacing: 10) {
                                    CheckRowToggle(isOn: model.selectedDups.contains(url)) { on in
                                        if on { model.selectedDups.insert(url) } else { model.selectedDups.remove(url) }
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(url.lastPathComponent).lineLimit(1)
                                        Text(url.deletingLastPathComponent().path)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer()
                                    Text(human(group.size))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                    Button {
                                        NSWorkspace.shared.activateFileViewerSelecting([url])
                                    } label: {
                                        Image(systemName: "folder")
                                    }
                                    .buttonStyle(.borderless)
                                    .pointerCursor()
                                }
                                .padding(.vertical, 2)
                            }
                        } header: {
                            HStack {
                                Text("\(group.files.count) 个相同文件 · 每个 \(human(group.size))")
                                Spacer()
                                Text("可释放 \(human(group.wasted))").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            HStack {
                Text("已选 \(model.selectedDups.count) 个副本 · \(human(model.selectedDupSize))")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    showConfirm = true
                } label: {
                    Label("移除选中的副本", systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .pointerCursor()
                .disabled(model.selectedDups.isEmpty || model.isScanningDups)
            }
            .padding(16)
        }
        .alert("确认移除", isPresented: $showConfirm) {
            Button("移到废纸篓", role: .destructive) { model.cleanDups() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将把 \(model.selectedDups.count) 个文件（\(human(model.selectedDupSize))）移到废纸篓。")
        }
    }
}
