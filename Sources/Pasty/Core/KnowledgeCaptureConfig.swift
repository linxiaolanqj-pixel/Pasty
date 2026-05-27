import Carbon.HIToolbox
import Foundation

/// 一个归档位置（侧边按钮）。
struct ArchiveSlot: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var path: String
    /// 该位置的 AI 精炼 Prompt（系统提示词）。空字符串时用默认 Prompt。
    var prompt: String

    static let defaultPrompt = """
    你是产品经理的个人知识库归档助手。请基于用户提供的零散信息整理为可追加到知识库的 Markdown，不要编造内容。

    严格输出 JSON（不要多余字符），格式：
    {
      "title": "本次新增的章节标题（不超过 30 字）",
      "summary": ["要点 1", "要点 2", "要点 3"],
      "markdown": "完整的 Markdown 内容，可使用三级以下标题、列表、加粗"
    }
    """
}

enum CaptureContentMode: String, CaseIterable, Codable, Identifiable {
    case raw         // 直接追加原文
    case refined     // 仅追加 AI 精炼版
    case both        // AI 精炼 + 原文摘录

    var id: String { rawValue }

    var label: String {
        switch self {
        case .raw: return "追加原文"
        case .refined: return "AI 精炼后追加"
        case .both: return "精炼 + 原文"
        }
    }
}

struct HotKeyConfig: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var displayName: String

    static var defaultCapture: HotKeyConfig {
        HotKeyConfig(
            keyCode: UInt32(kVK_ANSI_C),
            modifiers: UInt32(cmdKey | optionKey),
            displayName: "⌥⌘C"
        )
    }
}

struct LoggingSettings: Codable {
    var level: String
    var retentionDays: Int

    static var `default`: LoggingSettings {
        LoggingSettings(level: "info", retentionDays: 7)
    }
}

struct AIProviderConfig: Codable {
    var apiKey: String
    var endpoint: String
    var model: String
}

struct KnowledgeCaptureConfig: Codable {
    var provider: AIProviderConfig
    var slots: [ArchiveSlot]
    var captureHotKey: HotKeyConfig
    var defaultMode: CaptureContentMode
    var logging: LoggingSettings

    static let defaultSlots: [ArchiveSlot] = [
        ArchiveSlot(id: "knowledge", name: "顺手买知识库", path: "~/work/历史记录/顺手买信息.md", prompt: ""),
        ArchiveSlot(id: "daily", name: "今日杂记", path: "~/work/顺手买规划/杂七杂八.md", prompt: ""),
        ArchiveSlot(id: "todo", name: "待办", path: "~/work/顺手买规划/待办.md", prompt: ""),
        ArchiveSlot(id: "alignment", name: "产品分歧", path: "~/work/顺手买规划/产品分歧与对齐.md", prompt: ""),
        ArchiveSlot(id: "weekly", name: "周报素材", path: "~/work/顺手买规划/周报素材.md", prompt: "")
    ]

    static var `default`: KnowledgeCaptureConfig {
        KnowledgeCaptureConfig(
            provider: AIProviderConfig(
                apiKey: "",
                endpoint: "https://api.openai.com/v1/chat/completions",
                model: "gpt-4o-mini"
            ),
            slots: defaultSlots,
            captureHotKey: .defaultCapture,
            defaultMode: .refined,
            logging: .default
        )
    }

    enum CodingKeys: String, CodingKey {
        case provider, slots, captureHotKey, defaultMode, logging
    }

    init(provider: AIProviderConfig, slots: [ArchiveSlot], captureHotKey: HotKeyConfig, defaultMode: CaptureContentMode, logging: LoggingSettings) {
        self.provider = provider
        self.slots = slots
        self.captureHotKey = captureHotKey
        self.defaultMode = defaultMode
        self.logging = logging
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = KnowledgeCaptureConfig.default
        provider = try container.decodeIfPresent(AIProviderConfig.self, forKey: .provider) ?? defaults.provider
        slots = try container.decodeIfPresent([ArchiveSlot].self, forKey: .slots) ?? defaults.slots
        captureHotKey = try container.decodeIfPresent(HotKeyConfig.self, forKey: .captureHotKey) ?? defaults.captureHotKey
        defaultMode = try container.decodeIfPresent(CaptureContentMode.self, forKey: .defaultMode) ?? defaults.defaultMode
        logging = try container.decodeIfPresent(LoggingSettings.self, forKey: .logging) ?? defaults.logging
    }
}
