import SwiftUI
import AppKit

struct MenuBarView: View {
    @EnvironmentObject var model: MenuBarModel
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
        case 2: return "压力偏高"
        case 4: return "压力紧张"
        default: return "压力正常"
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
        }
        .padding(14)
        .frame(width: 344)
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
                Text("内存占用").font(.headline)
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
                Text("已用 \(humanBinary(Int64(model.memoryUsed))) / 共 \(humanBinary(Int64(model.memoryTotal)))")
                Spacer()
                Text("已压缩 \(humanBinary(Int64(model.memoryCompressed)))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var diskSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("磁盘可用", systemImage: "internaldrive")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(human(model.diskFree))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text("共 \(human(model.diskTotal))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var networkSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label("实时网速", systemImage: "network")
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
                Text("应用内存占用").font(.headline)
                Spacer()
                Text("\(model.appUsages.count) 个运行中")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if model.appUsages.isEmpty {
                Text("正在读取进程信息…")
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
        if let window = NSApp.windows.first(where: { $0.title == "托予净化" && $0.styleMask.contains(.titled) }) {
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
                Text("打开面板")
                Spacer()
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(openHover ? Color.primary.opacity(0.07) : Color.clear)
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
                Text("退出托予净化")
                Spacer()
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(quitHover ? Color.primary.opacity(0.07) : Color.clear)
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
    let usage: AppUsage
    @State private var rowHover = false
    @State private var buttonHover = false
    @State private var showConfirm = false

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: usage.icon)
                .resizable()
                .frame(width: 20, height: 20)
            Text(usage.name)
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(humanBinary(Int64(usage.memory)))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Button {
                showConfirm = true
            } label: {
                Text("强退")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.red.opacity(buttonHover ? 0.22 : 0.12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.red.opacity(0.38), lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                buttonHover = hovering
                if hovering {
                    NSCursor.pointingHand.set()
                } else {
                    NSCursor.arrow.set()
                }
            }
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
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(rowHover ? Color.primary.opacity(0.07) : Color.clear)
        )
        .onHover { hovering in
            rowHover = hovering
        }
    }
}

struct ForceQuitPopconfirm: View {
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
                    Text("强制退出“\(usage.name)”？")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(2)
                    Text("未保存的数据可能会丢失。")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Spacer()
                Button("取消") {
                    onCancel()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .pointerCursor()

                Button("确定强退") {
                    onConfirm()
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
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(nsColor: .controlBackgroundColor))

                Path { p in
                    for i in 1...3 {
                        let y = h * CGFloat(i) / 4
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: w, y: y))
                    }
                }
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                .clipShape(RoundedRectangle(cornerRadius: 8))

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
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Path { p in
                        p.addLines(points)
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}
