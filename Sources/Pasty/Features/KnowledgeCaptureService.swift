import AppKit
import Foundation

struct ArchiveResult {
    let destination: URL
    let title: String
    let summary: [String]
}

@MainActor
final class KnowledgeCaptureService {
    static let shared = KnowledgeCaptureService()

    private let fileManager = FileManager.default

    private init() {}

    var configURL: URL {
        appSupportDir.appendingPathComponent("capture-config.json")
    }

    func ensureConfigFile() {
        try? fileManager.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
        guard !fileManager.fileExists(atPath: configURL.path) else { return }
        do {
            let data = try JSONEncoder.pretty.encode(KnowledgeCaptureConfig.default)
            try data.write(to: configURL, options: [.atomic])
        } catch {
            NSLog("[Pasty] create capture config failed: \(error)")
        }
    }

    func loadUserConfig() -> KnowledgeCaptureConfig {
        ensureConfigFile()
        guard let data = try? Data(contentsOf: configURL) else {
            return .default
        }

        if let legacy = try? JSONDecoder().decode(LegacyKnowledgeCaptureConfig.self, from: data),
           legacy.looksLikeLegacy {
            let migrated = legacy.toModern()
            try? saveUserConfig(migrated)
            AppLogger.log("info", "已迁移旧版本配置到新格式")
            return migrated
        }

        if let decoded = try? JSONDecoder().decode(KnowledgeCaptureConfig.self, from: data) {
            return decoded
        }
        return .default
    }

    func saveUserConfig(_ config: KnowledgeCaptureConfig) throws {
        try fileManager.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
        let data = try JSONEncoder.pretty.encode(config)
        try data.write(to: configURL, options: [.atomic])
        AppLogger.log("info", "保存配置：\(configURL.path)")
    }

    func openConfigFile() {
        ensureConfigFile()
        NSWorkspace.shared.open(configURL)
    }

    func openSlot(_ slot: ArchiveSlot) {
        let url = URL(fileURLWithPath: expandTilde(slot.path))
        NSWorkspace.shared.open(url)
    }

    /// 把选中内容按指定模式归档到给定位置。
    func archive(slot: ArchiveSlot, mode: CaptureContentMode, sourceText: String) async throws -> ArchiveResult {
        let config = loadUserConfig()

        let url = URL(fileURLWithPath: expandTilde(slot.path))
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fileManager.fileExists(atPath: url.path) {
            let header = "# \(url.deletingPathExtension().lastPathComponent)\n\n"
            try header.write(to: url, atomically: true, encoding: .utf8)
        }

        let refined: RefinedPayload?
        switch mode {
        case .raw:
            refined = nil
        case .refined, .both:
            refined = try await callAI(slot: slot, sourceText: sourceText, config: config)
        }

        let entry = buildMarkdown(mode: mode, refined: refined, sourceText: sourceText)

        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        if let data = entry.data(using: .utf8) {
            try handle.write(contentsOf: data)
        }
        try handle.close()

        let title = refined?.title ?? fallbackTitle(from: sourceText)
        let summary = refined?.summary ?? []
        AppLogger.log("info", "归档完成：\(slot.id) -> \(url.path) · \(mode.rawValue)")
        return ArchiveResult(destination: url, title: title, summary: summary)
    }

    private func buildMarkdown(mode: CaptureContentMode, refined: RefinedPayload?, sourceText: String) -> String {
        let timestamp = CaptureDateFormatter.shared.string(from: Date())
        let trimmedSource = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)

        let title = refined?.title ?? fallbackTitle(from: trimmedSource)
        var blocks: [String] = []
        blocks.append("## \(timestamp) · \(title)")

        if let refined {
            blocks.append(refined.markdown.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        switch mode {
        case .raw:
            blocks.append("### 原文")
            blocks.append(trimmedSource)
        case .both:
            blocks.append("### 原文摘录")
            blocks.append(trimmedSource)
        case .refined:
            break
        }

        return "\n\n---\n\n" + blocks.joined(separator: "\n\n") + "\n"
    }

    private func fallbackTitle(from text: String) -> String {
        let firstLine = text
            .split(whereSeparator: { $0.isNewline })
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "新归档"
        return String(firstLine.prefix(30))
    }

    private func callAI(slot: ArchiveSlot, sourceText: String, config: KnowledgeCaptureConfig) async throws -> RefinedPayload {
        guard !config.provider.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CaptureError.requestFailed("未配置 API Key，无法执行 AI 精炼")
        }

        var request = URLRequest(url: URL(string: config.provider.endpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.provider.apiKey)", forHTTPHeaderField: "Authorization")

        let systemPrompt = slot.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ArchiveSlot.defaultPrompt
            : slot.prompt
        let userPrompt = """
        归档位置：\(slot.name)
        请基于以下原始信息生成归档内容：

        ----
        \(sourceText)
        ----
        """

        request.httpBody = try JSONEncoder().encode(ChatCompletionRequest(
            model: config.provider.model,
            messages: [
                ChatMessage(role: "system", content: systemPrompt),
                ChatMessage(role: "user", content: userPrompt)
            ],
            temperature: 0.2,
            response_format: ResponseFormat(type: "json_object")
        ))

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? ""
            AppLogger.log("error", "AI 请求失败：HTTP \(http.statusCode)")
            throw CaptureError.requestFailed("HTTP \(http.statusCode): \(body)")
        }

        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines),
              !content.isEmpty else {
            throw CaptureError.emptyResponse
        }

        return parseRefinedPayload(from: content)
    }

    private func parseRefinedPayload(from raw: String) -> RefinedPayload {
        let cleaned = raw
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let data = cleaned.data(using: .utf8),
           let payload = try? JSONDecoder().decode(RefinedPayload.self, from: data) {
            return payload
        }
        return RefinedPayload(title: "AI 归档", summary: [], markdown: raw)
    }

    private var appSupportDir: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("Pasty", isDirectory: true)
    }

    private func expandTilde(_ path: String) -> String {
        (path as NSString).expandingTildeInPath
    }
}

enum CaptureError: LocalizedError {
    case emptyResponse
    case requestFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyResponse: return "AI 返回为空"
        case .requestFailed(let message): return message
        }
    }
}

private struct RefinedPayload: Decodable {
    let title: String
    let summary: [String]
    let markdown: String
}

private enum CaptureDateFormatter {
    static let shared: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
}

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let temperature: Double
    let response_format: ResponseFormat?
}

private struct ResponseFormat: Encodable {
    let type: String
}

private struct ChatMessage: Codable {
    let role: String
    let content: String
}

private struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        let message: ChatMessage
    }
    let choices: [Choice]
}

private extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private struct LegacyKnowledgeCaptureConfig: Decodable {
    let provider: AIProviderConfig?
    let destinations: [String: String]?
    let prompts: [String: String]?
    let hotKeys: LegacyHotKeySettings?
    let logging: LoggingSettings?

    var looksLikeLegacy: Bool {
        destinations != nil || hotKeys != nil
    }

    func toModern() -> KnowledgeCaptureConfig {
        let defaults = KnowledgeCaptureConfig.default
        let legacyTitles: [String: String] = [
            "daily": "今日杂记",
            "knowledge": "顺手买知识库",
            "todo": "待办",
            "alignment": "产品分歧",
            "weekly": "周报素材"
        ]
        let orderedIds = ["knowledge", "daily", "todo", "alignment", "weekly"]
        let slots: [ArchiveSlot] = orderedIds.map { id in
            ArchiveSlot(
                id: id,
                name: legacyTitles[id] ?? id,
                path: destinations?[id]
                    ?? defaults.slots.first(where: { $0.id == id })?.path
                    ?? "~/work/笔记.md",
                prompt: prompts?[id] ?? ""
            )
        }
        return KnowledgeCaptureConfig(
            provider: provider ?? defaults.provider,
            slots: slots,
            captureHotKey: hotKeys?.capture ?? defaults.captureHotKey,
            defaultMode: .refined,
            logging: logging ?? defaults.logging
        )
    }
}

private struct LegacyHotKeySettings: Decodable {
    let capture: HotKeyConfig?
}
