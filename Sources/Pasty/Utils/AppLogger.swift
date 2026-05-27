import AppKit
import Foundation

@MainActor
enum AppLogger {
    static var logsDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("Pasty/logs", isDirectory: true)
    }

    static func log(_ level: String, _ message: String) {
        do {
            try FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
            let fileURL = logsDir.appendingPathComponent("\(LogDateFormatter.file.string(from: Date())).log")
            let line = "\(LogDateFormatter.line.string(from: Date())) [\(level.uppercased())] \(message)\n"
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                try line.write(to: fileURL, atomically: true, encoding: .utf8)
            } else {
                let handle = try FileHandle(forWritingTo: fileURL)
                try handle.seekToEnd()
                if let data = line.data(using: .utf8) {
                    try handle.write(contentsOf: data)
                }
                try handle.close()
            }
        } catch {
            NSLog("[Pasty] write log failed: \(error)")
        }
    }

    static func openLogsDirectory() {
        try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(logsDir)
    }
}

private enum LogDateFormatter {
    static let file: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static let line: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()
}
