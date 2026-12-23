import SwiftUI
import AppKit

struct DuplicatesView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var loc: LocalizationManager
    @State private var showConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: loc.t("重复文件", "Duplicates"),
                    subtitle: loc.t(
                        "按文件大小与 SHA-256 校验 · 共 \(model.dupGroups.count) 组，可释放 \(human(model.duplicateWasted))",
                        "Verified by size and SHA-256 · \(model.dupGroups.count) groups, \(human(model.duplicateWasted)) reclaimable"
                    )
                )
                Spacer()
                Button {
                    model.startDupScan()
                } label: {
                    Label(model.isScanningDups ? loc.t("扫描中…", "Scanning…") : loc.t("开始查找", "Find Duplicates"), systemImage: "magnifyingglass")
                }
                .pointerCursor()
                .disabled(model.isScanningDups || model.isScanning)
            }
            .padding(20)

            if model.isScanningDups {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(model.dupProgress.isEmpty ? loc.t("正在扫描…", "Scanning…") : model.dupProgress)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.dupGroups.isEmpty {
                EmptyHint(
                    icon: "doc.on.doc",
                    title: loc.t("没有发现重复文件", "No duplicates found"),
                    message: loc.t(
                        "点击“开始查找”扫描桌面、文稿、下载、影片、音乐和图片目录（至少 1 MB 的文件参与比对）。",
                        "Click “Find Duplicates” to scan Desktop, Documents, Downloads, Movies, Music and Pictures (files of at least 1 MB are compared)."
                    )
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
                                Text(loc.t(
                                    "\(group.files.count) 个相同文件 · 每个 \(human(group.size))",
                                    "\(group.files.count) identical files · \(human(group.size)) each"
                                ))
                                Spacer()
                                Text(loc.t("可释放 \(human(group.wasted))", "\(human(group.wasted)) reclaimable"))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            HStack {
                Text(loc.t(
                    "已选 \(model.selectedDups.count) 个副本 · \(human(model.selectedDupSize))",
                    "\(model.selectedDups.count) duplicates selected · \(human(model.selectedDupSize))"
                ))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    showConfirm = true
                } label: {
                    Label(loc.t("移除选中的副本", "Remove Selected"), systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .pointerCursor()
                .disabled(model.selectedDups.isEmpty || model.isScanningDups)
            }
            .padding(16)
        }
        .alert(Text(loc.t("确认移除", "Confirm Removal")), isPresented: $showConfirm) {
            Button(role: .destructive) {
                model.cleanDups()
            } label: {
                Text(loc.t("移到废纸篓", "Move to Trash"))
            }
            Button(role: .cancel) {} label: {
                Text(loc.t("取消", "Cancel"))
            }
        } message: {
            Text(loc.t(
                "将把 \(model.selectedDups.count) 个文件（\(human(model.selectedDupSize))）移到废纸篓。",
                "\(model.selectedDups.count) files (\(human(model.selectedDupSize))) will be moved to the Trash."
            ))
        }
    }
}
