import SwiftUI
import AppKit

struct LargeView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var loc: LocalizationManager
    @State private var showConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: loc.t("大文件", "Large Files"),
                    subtitle: loc.t(
                        "大于 100 MB 的文件 · 共 \(model.largeFiles.count) 个（\(human(model.largeTotal))）",
                        "Files over 100 MB · \(model.largeFiles.count) found (\(human(model.largeTotal)))"
                    )
                )
                Spacer()
                Button(loc.t("全选", "Select All")) {
                    model.selectedLarge = Set(model.largeFiles.map { $0.url })
                }
                .pointerCursor()
                .disabled(model.largeFiles.isEmpty)
                Button(loc.t("取消全选", "Deselect All")) {
                    model.selectedLarge.removeAll()
                }
                .pointerCursor()
                .disabled(model.largeFiles.isEmpty)
                Button {
                    model.refreshLarge()
                } label: {
                    Label(loc.t("重新扫描", "Rescan"), systemImage: "arrow.clockwise")
                }
                .pointerCursor()
                .disabled(model.isScanning)
            }
            .padding(20)

            if model.largeFiles.isEmpty {
                EmptyHint(
                    icon: "doc",
                    title: model.isScanning ? loc.t("正在扫描大文件…", "Scanning for large files…") : loc.t("没有发现大文件", "No large files found"),
                    message: loc.t(
                        "只扫描桌面、文稿、下载、影片、音乐和图片目录，不进入应用程序包内部。",
                        "Scans Desktop, Documents, Downloads, Movies, Music and Pictures; app bundles are skipped."
                    )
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
                            .help(Text(loc.t("在 Finder 中显示", "Reveal in Finder")))
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            HStack {
                Text(loc.t(
                    "已选 \(model.selectedLarge.count) 个 · \(human(model.selectedLargeSize))",
                    "\(model.selectedLarge.count) selected · \(human(model.selectedLargeSize))"
                ))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    showConfirm = true
                } label: {
                    Label(loc.t("移到废纸篓", "Move to Trash"), systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .pointerCursor()
                .disabled(model.selectedLarge.isEmpty || model.isScanning)
            }
            .padding(16)
        }
        .alert(Text(loc.t("确认移除", "Confirm Removal")), isPresented: $showConfirm) {
            Button(role: .destructive) {
                model.cleanLarge()
            } label: {
                Text(loc.t("移到废纸篓", "Move to Trash"))
            }
            Button(role: .cancel) {} label: {
                Text(loc.t("取消", "Cancel"))
            }
        } message: {
            Text(loc.t(
                "将把 \(model.selectedLarge.count) 个文件（\(human(model.selectedLargeSize))）移到废纸篓。",
                "\(model.selectedLarge.count) files (\(human(model.selectedLargeSize))) will be moved to the Trash."
            ))
        }
    }
}
