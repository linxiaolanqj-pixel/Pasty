import Combine
import Foundation

@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    @Published var config: KnowledgeCaptureConfig
    @Published var status: String?

    private init() {
        self.config = KnowledgeCaptureService.shared.loadUserConfig()
    }

    func reload() {
        config = KnowledgeCaptureService.shared.loadUserConfig()
        status = "已刷新"
    }

    func save() {
        do {
            try KnowledgeCaptureService.shared.saveUserConfig(config)
            HotKeyManager.shared.reregister(config.captureHotKey)
            status = "已保存"
        } catch {
            status = "保存失败：\(error.localizedDescription)"
        }
    }

    func resetAll() {
        config = .default
        save()
    }

    func addSlot() {
        let newSlot = ArchiveSlot(
            id: UUID().uuidString,
            name: "新归档位置",
            path: "~/work/笔记.md",
            prompt: ""
        )
        config.slots.append(newSlot)
    }

    func removeSlot(_ slot: ArchiveSlot) {
        config.slots.removeAll(where: { $0.id == slot.id })
    }
}
