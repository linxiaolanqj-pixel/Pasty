import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    private init() {}

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView(store: .shared))
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 760, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            w.title = "Pasty 设置"
            w.contentViewController = hosting
            w.isReleasedWhenClosed = false
            window = w
        }
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct SettingsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(spacing: 0) {
            TabView {
                GeneralSettingsTab(store: store)
                    .tabItem { Text("常规") }
                SlotsSettingsTab(store: store)
                    .tabItem { Text("归档位置") }
                LLMSettingsTab(store: store)
                    .tabItem { Text("LLM") }
                AdvancedSettingsTab(store: store)
                    .tabItem { Text("高级") }
            }
            Divider()
            footer
        }
        .padding(18)
    }

    private var footer: some View {
        HStack {
            if let status = store.status {
                Text(status)
                    .font(.system(size: 12))
                    .foregroundStyle(status.hasPrefix("保存失败") ? .red : .secondary)
            }
            Spacer()
            Button("重新加载") {
                store.reload()
            }
            Button("保存设置") {
                store.save()
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding(.top, 12)
    }
}

private struct GeneralSettingsTab: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Form {
            Section("快捷键") {
                HotKeyEditor(title: "AI 归档", hotKey: $store.config.captureHotKey)
                Text("保存后立刻重新注册全局快捷键。若被其他 App 占用，Pasty 会在日志中记录。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("默认内容形式") {
                Picker("默认", selection: $store.config.defaultMode) {
                    ForEach(CaptureContentMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Text("每次按下归档快捷键时，弹窗里的默认选项。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 12)
    }
}

private struct SlotsSettingsTab: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("归档位置（弹窗按钮）")
                    .font(.system(size: 13, weight: .medium))
                Spacer()
                Button {
                    store.addSlot()
                } label: {
                    Label("新增", systemImage: "plus")
                }
            }
            ScrollView {
                VStack(spacing: 12) {
                    ForEach($store.config.slots) { $slot in
                        SlotEditor(slot: $slot) {
                            store.removeSlot(slot)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(.top, 12)
    }
}

private struct SlotEditor: View {
    @Binding var slot: ArchiveSlot
    let onDelete: () -> Void

    @State private var expanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("名称", text: $slot.name)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 160)
                TextField("路径，例如 ~/work/笔记.md", text: $slot.path)
                    .textFieldStyle(.roundedBorder)
                Button {
                    KnowledgeCaptureService.shared.openSlot(slot)
                } label: {
                    Image(systemName: "arrow.up.right.square")
                }
                .help("打开文件")
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                }
            }

            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("仅在内容形式为 AI 精炼或 精炼+原文 时生效。留空时使用默认 Prompt。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextEditor(text: $slot.prompt)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(minHeight: 140)
                        .border(Color.secondary.opacity(0.25))
                }
                .padding(.top, 6)
            } label: {
                Text("AI 精炼 Prompt")
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.secondary.opacity(0.08))
        )
    }
}

private struct LLMSettingsTab: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Form {
            Section("模型配置") {
                SecureField("API Key", text: $store.config.provider.apiKey)
                TextField("Endpoint", text: $store.config.provider.endpoint)
                TextField("Model", text: $store.config.provider.model)
                Text("支持 OpenAI 兼容的 Chat Completions 接口，需要支持 JSON 输出模式。API Key 留空时无法使用 AI 精炼，但仍可使用原文归档。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 12)
    }
}

private struct AdvancedSettingsTab: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Form {
            Section("系统权限") {
                HStack {
                    Text("辅助功能权限")
                    Spacer()
                    Text(Permissions.isAccessibilityTrusted ? "已授权" : "未授权")
                        .foregroundStyle(Permissions.isAccessibilityTrusted ? .green : .red)
                }
                HStack {
                    Button("重新授权") {
                        Permissions.promptAccessibility()
                    }
                    Button("刷新状态") {
                        store.status = Permissions.isAccessibilityTrusted ? "辅助功能权限已授权" : "辅助功能权限未授权"
                    }
                    Button("打开系统设置") {
                        Permissions.openAccessibilitySettings()
                    }
                }
                Text("AI 归档功能需要辅助功能权限，用于模拟 ⌘C 捕捉选中文本。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("日志") {
                Picker("级别", selection: $store.config.logging.level) {
                    Text("debug").tag("debug")
                    Text("info").tag("info")
                    Text("warning").tag("warning")
                    Text("error").tag("error")
                }
                Stepper("保留天数：\(store.config.logging.retentionDays)", value: $store.config.logging.retentionDays, in: 1...90)
                HStack {
                    Button("打开日志目录") {
                        AppLogger.openLogsDirectory()
                    }
                    Button("打开配置文件") {
                        KnowledgeCaptureService.shared.openConfigFile()
                    }
                }
            }

            Section("危险操作") {
                Button("重置所有设置") {
                    store.resetAll()
                }
            }
        }
        .padding(.top, 12)
    }
}

private struct HotKeyEditor: View {
    let title: String
    @Binding var hotKey: HotKeyConfig

    var body: some View {
        HStack {
            Text(title)
                .frame(width: 80, alignment: .leading)
            Picker("修饰键", selection: modifierBinding) {
                ForEach(HotKeyPreset.modifiers) { preset in
                    Text(preset.name).tag(preset.modifiers)
                }
            }
            .labelsHidden()
            Picker("按键", selection: keyBinding) {
                ForEach(HotKeyPreset.keys) { key in
                    Text(key.name).tag(key.code)
                }
            }
            .labelsHidden()
            Spacer()
            Text(hotKey.displayName)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.14)))
        }
    }

    private var modifierBinding: Binding<UInt32> {
        Binding(
            get: { hotKey.modifiers },
            set: { value in
                hotKey.modifiers = value
                hotKey.displayName = HotKeyPreset.displayName(for: hotKey)
            }
        )
    }

    private var keyBinding: Binding<UInt32> {
        Binding(
            get: { hotKey.keyCode },
            set: { value in
                hotKey.keyCode = value
                hotKey.displayName = HotKeyPreset.displayName(for: hotKey)
            }
        )
    }
}

private struct HotKeyOption: Identifiable {
    let id = UUID()
    let name: String
    let code: UInt32
}

private struct HotKeyModifierOption: Identifiable {
    let id = UUID()
    let name: String
    let modifiers: UInt32
}

private enum HotKeyPreset {
    static let modifiers: [HotKeyModifierOption] = [
        HotKeyModifierOption(name: "⌘⇧", modifiers: UInt32(cmdKey | shiftKey)),
        HotKeyModifierOption(name: "⌥⌘", modifiers: UInt32(optionKey | cmdKey)),
        HotKeyModifierOption(name: "⌃⌘", modifiers: UInt32(controlKey | cmdKey)),
        HotKeyModifierOption(name: "⌃⌥⌘", modifiers: UInt32(controlKey | optionKey | cmdKey))
    ]

    static let keys: [HotKeyOption] = [
        HotKeyOption(name: "A", code: UInt32(kVK_ANSI_A)),
        HotKeyOption(name: "C", code: UInt32(kVK_ANSI_C)),
        HotKeyOption(name: "D", code: UInt32(kVK_ANSI_D)),
        HotKeyOption(name: "F", code: UInt32(kVK_ANSI_F)),
        HotKeyOption(name: "K", code: UInt32(kVK_ANSI_K)),
        HotKeyOption(name: "P", code: UInt32(kVK_ANSI_P)),
        HotKeyOption(name: "S", code: UInt32(kVK_ANSI_S)),
        HotKeyOption(name: "V", code: UInt32(kVK_ANSI_V))
    ]

    static func displayName(for hotKey: HotKeyConfig) -> String {
        let modifier = modifiers.first(where: { $0.modifiers == hotKey.modifiers })?.name ?? "自定义"
        let key = keys.first(where: { $0.code == hotKey.keyCode })?.name ?? "?"
        return "\(modifier)\(key)"
    }
}
