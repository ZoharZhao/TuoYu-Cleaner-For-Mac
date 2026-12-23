import Foundation
import Darwin
import AppKit

struct MemorySnapshot {
    let total: UInt64
    let used: UInt64
    let appMemory: UInt64
    let wired: UInt64
    let compressed: UInt64
    let cached: UInt64
    let pressureLevel: Int
}

func readMemorySnapshot() -> MemorySnapshot {
    let total = ProcessInfo.processInfo.physicalMemory
    var stats = vm_statistics64_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &stats) { ptr in
        ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { p in
            host_statistics64(mach_host_self(), HOST_VM_INFO64, p, &count)
        }
    }
    let page = UInt64(vm_kernel_page_size)
    var appMem: UInt64 = 0
    var wired: UInt64 = 0
    var compressed: UInt64 = 0
    var cached: UInt64 = 0
    if kr == KERN_SUCCESS {
        appMem = UInt64(stats.internal_page_count) * page
        wired = UInt64(stats.wire_count) * page
        compressed = UInt64(stats.compressor_page_count) * page
        cached = (UInt64(stats.external_page_count) + UInt64(stats.purgeable_count)) * page
    }
    let used = min(total, appMem + wired + compressed)

    var level: Int32 = 1
    var size = MemoryLayout<Int32>.size
    if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) != 0 {
        level = 1
    }
    return MemorySnapshot(
        total: total,
        used: used,
        appMemory: appMem,
        wired: wired,
        compressed: compressed,
        cached: cached,
        pressureLevel: Int(level)
    )
}

struct NetworkCounters {
    let rx: UInt64
    let tx: UInt64
}

func readNetworkCounters() -> NetworkCounters {
    var addr: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&addr) == 0 else { return NetworkCounters(rx: 0, tx: 0) }
    defer { freeifaddrs(addr) }
    var rx: UInt64 = 0
    var tx: UInt64 = 0
    var ptr = addr
    while let p = ptr {
        let ifa = p.pointee
        if let namePtr = ifa.ifa_name {
            let name = String(cString: namePtr)
            if name != "lo0",
               ifa.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
               let dataPtr = ifa.ifa_data {
                let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                rx &+= UInt64(data.ifi_ibytes)
                tx &+= UInt64(data.ifi_obytes)
            }
        }
        ptr = ifa.ifa_next
    }
    return NetworkCounters(rx: rx, tx: tx)
}

struct DiskSnapshot {
    let total: Int64
    let free: Int64
}

func readDiskSnapshot() -> DiskSnapshot {
    let keys: Set<URLResourceKey> = [
        .volumeAvailableCapacityForImportantUsageKey,
        .volumeAvailableCapacityKey,
        .volumeTotalCapacityKey,
    ]
    if let v = try? FileManager.default.homeDirectoryForCurrentUser.resourceValues(forKeys: keys) {
        let total = Int64(v.volumeTotalCapacity ?? 0)
        let free = v.volumeAvailableCapacityForImportantUsage ?? Int64(v.volumeAvailableCapacity ?? 0)
        return DiskSnapshot(total: total, free: free)
    }
    return DiskSnapshot(total: 0, free: 0)
}

/// 返回 pid -> 物理内存占用（字节）
func runningAppMemory() -> [pid_t: UInt64] {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/bin/ps")
    task.arguments = ["-axo", "pid=,rss="]
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    do {
        try task.run()
    } catch {
        return [:]
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard let text = String(data: data, encoding: .utf8) else { return [:] }
    var map: [pid_t: UInt64] = [:]
    for line in text.split(separator: "\n") {
        let parts = line.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2,
              let pid = Int32(parts[0]),
              let rssKB = UInt64(parts[1]) else { continue }
        map[pid] = rssKB * 1024
    }
    return map
}
