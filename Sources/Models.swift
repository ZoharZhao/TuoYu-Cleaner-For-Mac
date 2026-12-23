import Foundation

func human(_ bytes: Int64) -> String {
    if bytes <= 0 { return "0 B" }
    if bytes < 1024 { return "\(bytes) B" }
    let f = ByteCountFormatter()
    f.countStyle = .file
    f.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
    return f.string(fromByteCount: bytes)
}

/// 内存、速率等按 1024 进位显示，和活动监视器 / 系统信息一致
func humanBinary(_ bytes: Int64) -> String {
    if bytes <= 0 { return "0 B" }
    if bytes < 1024 { return "\(bytes) B" }
    let f = ByteCountFormatter()
    f.countStyle = .memory
    f.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
    return f.string(fromByteCount: bytes)
}

func dateString(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: L10n.isEnglish ? "en_US" : "zh_CN")
    f.dateStyle = .medium
    f.timeStyle = .none
    return f.string(from: date)
}

func iconFor(_ url: URL) -> String {
    switch url.pathExtension.lowercased() {
    case "zip", "rar", "7z", "dmg", "pkg", "tar", "gz", "bz2", "xz":
        return "archivebox"
    case "mp4", "mov", "mkv", "avi", "webm":
        return "film"
    case "mp3", "wav", "aiff", "m4a", "flac", "aac":
        return "music.note"
    case "jpg", "jpeg", "png", "heic", "gif", "tiff", "psd", "raw":
        return "photo"
    case "pdf":
        return "doc.richtext"
    case "iso":
        return "opticaldisc"
    default:
        return "doc"
    }
}

struct JunkItem: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let size: Int64
    let category: String
    let permanent: Bool
    let defaultSelected: Bool
}

struct LargeFile: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    let size: Int64
    let modified: Date
}

struct DupGroup: Identifiable {
    let id = UUID()
    let size: Int64
    let files: [URL]

    var wasted: Int64 {
        Int64(max(0, files.count - 1)) * size
    }
}

struct AppInfo: Identifiable, Hashable {
    let url: URL
    let name: String
    let bundleID: String?
    let version: String
    let size: Int64

    var id: String { url.path }
}

struct LeftoverItem: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    let size: Int64
    let kind: String
    let recommended: Bool
}

enum JunkCategory {
    static let order = [
        "用户缓存",
        "应用日志",
        "崩溃报告",
        "Xcode 派生数据",
        "模拟器缓存",
        "iOS 设备备份",
        "旧下载 (>90天)",
        "废纸篓",
    ]
}
