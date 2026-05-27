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
                HotKeyRecorderField(title: "AI 归档", hotKey: $store.config.captureHotKey)
                Text("点击快捷键框，按下任意组合键即可录制（如 ⌥⌘C）。保存后立即重新注册全局快捷键，若被其他 App 占用 Pasty 会写入日志。")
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

private struct HotKeyRecorderField: View {
    let title: String
    @Binding var hotKey: HotKeyConfig

    @State private var isRecording: Bool = false

    var body: some View {
        HStack {
            Text(title)
                .frame(width: 80, alignment: .leading)
            Button {
                isRecording.toggle()
            } label: {
                Text(isRecording ? "按下任意组合键…  (Esc 取消)" : hotKey.displayName)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isRecording ? .secondary : .primary)
                    .frame(minWidth: 200, alignment: .center)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isRecording ? Color.accentColor.opacity(0.20) : Color.secondary.opacity(0.14))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(isRecording ? Color.accentColor : Color.clear, lineWidth: 1.5)
                    )
            }
            .buttonStyle(.plain)
            .background(
                HotKeyRecorderMonitor(isRecording: $isRecording, hotKey: $hotKey)
                    .frame(width: 0, height: 0)
            )
            Spacer()
            Button("重置") {
                hotKey = .defaultCapture
            }
        }
    }
}

private struct HotKeyRecorderMonitor: NSViewRepresentable {
    @Binding var isRecording: Bool
    @Binding var hotKey: HotKeyConfig

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if isRecording {
            context.coordinator.startMonitoring(
                hotKey: $hotKey,
                isRecording: $isRecording
            )
        } else {
            context.coordinator.stopMonitoring()
        }
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.stopMonitoring()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        private var monitor: Any?

        func startMonitoring(hotKey: Binding<HotKeyConfig>, isRecording: Binding<Bool>) {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
                if event.keyCode == UInt16(kVK_Escape) {
                    isRecording.wrappedValue = false
                    return nil
                }

                let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                let hasMod = !flags.intersection([.command, .option, .shift, .control]).isEmpty
                guard hasMod else { return event }

                var carbonMods: UInt32 = 0
                if flags.contains(.command) { carbonMods |= UInt32(cmdKey) }
                if flags.contains(.option) { carbonMods |= UInt32(optionKey) }
                if flags.contains(.shift) { carbonMods |= UInt32(shiftKey) }
                if flags.contains(.control) { carbonMods |= UInt32(controlKey) }

                let keyCode = UInt32(event.keyCode)
                let display = HotKeyFormatter.displayName(
                    flags: flags,
                    keyCode: event.keyCode,
                    characters: event.charactersIgnoringModifiers
                )

                hotKey.wrappedValue = HotKeyConfig(
                    keyCode: keyCode,
                    modifiers: carbonMods,
                    displayName: display
                )
                isRecording.wrappedValue = false
                return nil
            }
        }

        func stopMonitoring() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
            monitor = nil
        }
    }
}

private enum HotKeyFormatter {
    static func displayName(flags: NSEvent.ModifierFlags, keyCode: UInt16, characters: String?) -> String {
        var parts: [String] = []
        if flags.contains(.control) { parts.append("⌃") }
        if flags.contains(.option) { parts.append("⌥") }
        if flags.contains(.shift) { parts.append("⇧") }
        if flags.contains(.command) { parts.append("⌘") }
        parts.append(keyName(keyCode: keyCode, characters: characters))
        return parts.joined()
    }

    private static func keyName(keyCode: UInt16, characters: String?) -> String {
        if let mapped = specialKeys[keyCode] { return mapped }
        if let chars = characters, !chars.isEmpty {
            return chars.uppercased()
        }
        return "Key\(keyCode)"
    }

    private static let specialKeys: [UInt16: String] = [
        UInt16(kVK_Return): "↩",
        UInt16(kVK_Tab): "⇥",
        UInt16(kVK_Space): "Space",
        UInt16(kVK_Delete): "⌫",
        UInt16(kVK_ForwardDelete): "⌦",
        UInt16(kVK_Escape): "⎋",
        UInt16(kVK_LeftArrow): "←",
        UInt16(kVK_RightArrow): "→",
        UInt16(kVK_DownArrow): "↓",
        UInt16(kVK_UpArrow): "↑",
        UInt16(kVK_F1): "F1",
        UInt16(kVK_F2): "F2",
        UInt16(kVK_F3): "F3",
        UInt16(kVK_F4): "F4",
        UInt16(kVK_F5): "F5",
        UInt16(kVK_F6): "F6",
        UInt16(kVK_F7): "F7",
        UInt16(kVK_F8): "F8",
        UInt16(kVK_F9): "F9",
        UInt16(kVK_F10): "F10",
        UInt16(kVK_F11): "F11",
        UInt16(kVK_F12): "F12"
    ]
}
