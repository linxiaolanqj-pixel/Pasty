import AppKit
import SwiftUI

@MainActor
final class CapturePanelController {
    static let shared = CapturePanelController()

    private var panel: NSPanel?
    private let state = CapturePanelState()

    private init() {}

    func captureSelectionAndShow() {
        SelectedTextCapture.capture { [weak self] text in
            guard let self else { return }
            guard let text, !text.isEmpty else {
                NSSound.beep()
                return
            }
            self.show(sourceText: text)
        }
    }

    func show(sourceText: String) {
        let config = KnowledgeCaptureService.shared.loadUserConfig()
        state.sourceText = sourceText
        state.slots = config.slots
        state.selectedSlotID = config.slots.first?.id
        state.mode = config.defaultMode
        state.isRunning = false
        state.errorMessage = nil
        state.customPath = ""

        if panel == nil {
            let hosting = NSHostingController(rootView: CapturePanelView(state: state, onClose: { [weak self] in
                self?.close()
            }))
            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 540),
                styleMask: [.titled, .closable, .nonactivatingPanel, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.title = "AI 归档"
            p.titlebarAppearsTransparent = true
            p.contentViewController = hosting
            panel = p
        }

        panel?.center()
        panel?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        panel?.orderOut(nil)
    }
}

@MainActor
final class CapturePanelState: ObservableObject {
    @Published var sourceText: String = ""
    @Published var slots: [ArchiveSlot] = []
    @Published var selectedSlotID: String?
    @Published var mode: CaptureContentMode = .refined
    @Published var customPath: String = ""
    @Published var isRunning: Bool = false
    @Published var errorMessage: String?
}

struct CapturePanelView: View {
    @ObservedObject var state: CapturePanelState
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            preview
            destinationSection
            modeSection
            Spacer(minLength: 0)
            footer
        }
        .padding(20)
        .frame(width: 560, height: 540)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("这堆信息你想做点什么？")
                .font(.system(size: 16, weight: .semibold))
            Text("选择归档位置和内容形式，Pasty 会按规则追加到本地 Markdown。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("已捕捉内容")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            ScrollView {
                Text(state.sourceText)
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(10)
            }
            .frame(height: 130)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.secondary.opacity(0.10))
            )
        }
    }

    private var destinationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("归档位置")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(state.slots) { slot in
                    slotButton(slot)
                }
                customSlotButton
            }
            if state.selectedSlotID == "__custom__" {
                TextField("自定义路径，例如 ~/work/笔记.md", text: $state.customPath)
                    .textFieldStyle(.roundedBorder)
            }
        }
    }

    private func slotButton(_ slot: ArchiveSlot) -> some View {
        let isSelected = state.selectedSlotID == slot.id
        return Button {
            state.selectedSlotID = slot.id
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(slot.name)
                    .font(.system(size: 13, weight: .medium))
                Text(slot.path)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var customSlotButton: some View {
        let isSelected = state.selectedSlotID == "__custom__"
        return Button {
            state.selectedSlotID = "__custom__"
        } label: {
            HStack {
                Image(systemName: "folder.badge.plus")
                Text("自定义路径…")
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("内容形式")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Picker("内容形式", selection: $state.mode) {
                ForEach(CaptureContentMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(modeHint)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private var modeHint: String {
        switch state.mode {
        case .raw: return "不调用 AI，直接把原文追加到 Markdown 文件。"
        case .refined: return "AI 把零散信息整理成结构化章节，再追加。"
        case .both: return "AI 整理出精炼章节，并在末尾保留一份原文摘录。"
        }
    }

    private var footer: some View {
        HStack {
            if let error = state.errorMessage {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
            Spacer()
            Button("取消", action: onClose)
                .keyboardShortcut(.cancelAction)
            Button {
                runArchive()
            } label: {
                HStack(spacing: 6) {
                    if state.isRunning {
                        ProgressView().scaleEffect(0.6)
                    }
                    Text(state.isRunning ? "归档中…" : "归档")
                }
                .frame(minWidth: 70)
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.isRunning || !canRun)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var canRun: Bool {
        guard !state.sourceText.isEmpty else { return false }
        if state.selectedSlotID == "__custom__" {
            return !state.customPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return state.selectedSlotID != nil
    }

    private func runArchive() {
        guard let slot = resolveSlot() else { return }
        state.isRunning = true
        state.errorMessage = nil
        let mode = state.mode
        let sourceText = state.sourceText

        Task {
            do {
                let result = try await KnowledgeCaptureService.shared.archive(
                    slot: slot,
                    mode: mode,
                    sourceText: sourceText
                )
                state.isRunning = false
                onClose()
                ToastPresenter.shared.showArchive(result)
            } catch {
                state.isRunning = false
                state.errorMessage = "归档失败：\(error.localizedDescription)"
            }
        }
    }

    private func resolveSlot() -> ArchiveSlot? {
        guard let id = state.selectedSlotID else { return nil }
        if id == "__custom__" {
            let trimmed = state.customPath.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            return ArchiveSlot(id: "__custom__", name: "自定义路径", path: trimmed, prompt: "")
        }
        return state.slots.first(where: { $0.id == id })
    }
}
