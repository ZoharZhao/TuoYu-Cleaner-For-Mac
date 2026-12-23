import SwiftUI
import AppKit

struct MenuBarView: View {
    @EnvironmentObject var model: MenuBarModel
    @EnvironmentObject var loc: LocalizationManager
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismissPanel
    @State private var quitHover = false
    @State private var openHover = false

    private var pressureColor: Color {
        switch model.pressureLevel {
        case 2: return Color(red: 0.95, green: 0.72, blue: 0.18)
        case 4: return Color(red: 0.92, green: 0.28, blue: 0.25)
        default: return Color(red: 0.25, green: 0.78, blue: 0.40)
        }
    }

    private var pressureLabel: String {
        switch model.pressureLevel {
        case 2: return loc.t("压力偏高", "High Pressure")
        case 4: return loc.t("压力紧张", "Critical Pressure")
        default: return loc.t("压力正常", "Pressure Normal")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            memorySection
            Divider()
            HStack(alignment: .top, spacing: 12) {
                diskSection
                Divider().frame(height: 46)
                networkSection
            }
            Divider()
            appsSection
            Divider()
            openWindowButton
            quitButton

            Text(AppMeta.attribution)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(14)
        .frame(width: 344)
        .tint(AppTheme.green)
        .onAppear {
            model.start()
            model.refreshNow()
        }
        .onDisappear {
            model.stop()
        }
    }

    private var memorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(loc.t("内存占用", "Memory Usage")).font(.headline)
                Spacer()
                Text(String(format: "%.1f%%", model.memoryPercent))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                HStack(spacing: 4) {
                    Circle().fill(pressureColor).frame(width: 7, height: 7)
                    Text(pressureLabel).font(.caption).foregroundStyle(.secondary)
                }
            }
            MemoryGraphView(history: model.memoryHistory, color: pressureColor)
                .frame(height: 64)
            HStack {
                Text(loc.t("已用 \(humanBinary(Int64(model.memoryUsed))) / 共 \(humanBinary(Int64(model.memoryTotal)))", "Used \(humanBinary(Int64(model.memoryUsed))) / \(humanBinary(Int64(model.memoryTotal)))"))
                Spacer()
                Text(loc.t("已压缩 \(humanBinary(Int64(model.memoryCompressed)))", "Compressed \(humanBinary(Int64(model.memoryCompressed)))"))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var diskSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(loc.t("磁盘可用", "Disk Free"), systemImage: "internaldrive")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(human(model.diskFree))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(loc.t("共 \(human(model.diskTotal))", "Total \(human(model.diskTotal))"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var networkSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(loc.t("实时网速", "Network Speed"), systemImage: "network")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                Text("↓").foregroundStyle(.blue)
                Text(speedString(model.downSpeed))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
            }
            HStack(spacing: 4) {
                Text("↑").foregroundStyle(.green)
                Text(speedString(model.upSpeed))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(loc.t("应用内存占用", "App Memory Usage")).font(.headline)
                Spacer()
                Text(loc.t("\(model.appUsages.count) 个运行中", "\(model.appUsages.count) running"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if model.appUsages.isEmpty {
                Text(loc.t("正在读取进程信息…", "Reading processes…"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 140, alignment: .center)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.appUsages) { usage in
                            AppUsageRow(usage: usage)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(height: 186)
            }
        }
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { ($0.title.hasPrefix("托予净化") || $0.title.hasPrefix("TuoYu Cleaner")) && $0.styleMask.contains(.titled) }) {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
        dismissPanel()
    }

    private var openWindowButton: some View {
        Button {
            openMainWindow()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "macwindow")
                Text(loc.t("打开面板", "Open Dashboard"))
                Spacer()
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .foregroundStyle(openHover ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                    .fill(openHover ? AppTheme.green : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .font(.system(size: 13, weight: .medium))
        .focusable(false)
        .focusEffectDisabled()
        .onHover { hovering in
            openHover = hovering
            if hovering {
                NSCursor.pointingHand.set()
            } else {
                NSCursor.arrow.set()
            }
        }
    }

    private var quitButton: some View {
        Button {
            NSApp.terminate(nil)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "power")
                Text(loc.t("退出托予净化", "Quit TuoYu Cleaner"))
                Spacer()
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .foregroundStyle(quitHover ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                    .fill(quitHover ? AppTheme.green : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .font(.system(size: 13, weight: .medium))
        .focusable(false)
        .focusEffectDisabled()
        .onHover { hovering in
            quitHover = hovering
            if hovering {
                NSCursor.pointingHand.set()
            } else {
                NSCursor.arrow.set()
            }
        }
    }

    private func speedString(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond < 1024 { return "0 KB/s" }
        let kb = bytesPerSecond / 1024
        if kb < 1024 { return String(format: "%.0f KB/s", kb) }
        let mb = kb / 1024
        if mb < 1024 { return String(format: "%.1f MB/s", mb) }
        return String(format: "%.2f GB/s", mb / 1024)
    }
}

struct AppUsageRow: View {
    @EnvironmentObject var model: MenuBarModel
    @EnvironmentObject var loc: LocalizationManager
    let usage: AppUsage
    @State private var rowHover = false
    @State private var showConfirm = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                .fill(rowHover ? AppTheme.green : Color.clear)

            HStack(spacing: 8) {
                Image(nsImage: usage.icon)
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(usage.name)
                    .font(.system(size: 12))
                    .foregroundStyle(rowHover ? Color.white : Color.primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(humanBinary(Int64(usage.memory)))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(rowHover ? Color.white.opacity(0.9) : Color.secondary)
                    .monospacedDigit()

                Text(loc.t("强退", "Force Quit"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                            .fill(Color(red: 1.0, green: 0.23, blue: 0.19))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))
                    .onTapGesture { showConfirm = true }
                    .pointerCursor()
                    .popover(isPresented: $showConfirm, attachmentAnchor: .rect(.bounds), arrowEdge: .trailing) {
                        ForceQuitPopconfirm(usage: usage) {
                            showConfirm = false
                            model.forceQuit(usage)
                        } onCancel: {
                            showConfirm = false
                        }
                    }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 5)
        }
        .onHover { hovering in
            rowHover = hovering
        }
    }
}

struct ForceQuitPopconfirm: View {
    @EnvironmentObject var loc: LocalizationManager
    let usage: AppUsage
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.system(size: 14))
                VStack(alignment: .leading, spacing: 3) {
                    Text(loc.t("强制退出“\(usage.name)”？", "Force quit “\(usage.name)”?"))
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(2)
                    Text(loc.t("未保存的数据可能会丢失。", "Unsaved data may be lost."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Spacer()
                Button {
                    onCancel()
                } label: {
                    Text(loc.t("取消", "Cancel"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()

                Button {
                    onConfirm()
                } label: {
                    Text(loc.t("确定强退", "Force Quit"))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.small)
                .pointerCursor()
            }
        }
        .padding(14)
        .frame(width: 240)
    }
}

struct MemoryGraphView: View {
    let history: [Double]
    let color: Color

    private let maxSamples = 60

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius)
                    .fill(Color(nsColor: .controlBackgroundColor))

                Path { p in
                    for i in 1...3 {
                        let y = h * CGFloat(i) / 4
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: w, y: y))
                    }
                }
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))

                if history.count > 1 {
                    let offset = maxSamples - history.count
                    let stepX = w / CGFloat(maxSamples - 1)
                    let points: [CGPoint] = history.enumerated().map { idx, value in
                        let x = CGFloat(offset + idx) * stepX
                        let ratio = min(max(value, 0), 100) / 100
                        let y = h - 3 - CGFloat(ratio) * (h - 6)
                        return CGPoint(x: x, y: y)
                    }

                    Path { p in
                        p.move(to: CGPoint(x: points[0].x, y: h))
                        for pt in points { p.addLine(to: pt) }
                        p.addLine(to: CGPoint(x: points[points.count - 1].x, y: h))
                        p.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.35), color.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))

                    Path { p in
                        p.addLines(points)
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius))
                }
            }
        }
    }
}
