import AppKit
import Carbon.HIToolbox

/// 注册全局 AI 归档热键。
/// 使用 Carbon RegisterEventHotKey 而非 NSEvent 全局监听，原因：
/// 1. 不需要"输入监控"权限，对用户更友好
/// 2. 性能更好，系统层面分发
@MainActor
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var captureHotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var onCaptureTrigger: (() -> Void)?

    private init() {}

    func register(onCaptureTrigger: @escaping () -> Void) {
        self.onCaptureTrigger = onCaptureTrigger
        installEventHandlerIfNeeded()
        reregister(KnowledgeCaptureService.shared.loadUserConfig().captureHotKey)
    }

    func reregister(_ hotKey: HotKeyConfig) {
        unregisterHotKeys()
        captureHotKeyRef = registerHotKey(
            keyCode: hotKey.keyCode,
            modifiers: hotKey.modifiers,
            id: 1
        )
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        InstallEventHandler(GetApplicationEventTarget(), { (_, eventRef, userData) -> OSStatus in
            guard let userData, let eventRef else { return noErr }
            let mgr = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            var hotKeyID = EventHotKeyID()
            GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            DispatchQueue.main.async {
                if hotKeyID.id == 1 {
                    mgr.onCaptureTrigger?()
                }
            }
            return noErr
        }, 1, &eventType, selfPtr, &eventHandler)
    }

    func unregister() {
        unregisterHotKeys()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
        onCaptureTrigger = nil
    }

    private func unregisterHotKeys() {
        if let captureHotKeyRef {
            UnregisterEventHotKey(captureHotKeyRef)
            self.captureHotKeyRef = nil
        }
    }

    private func registerHotKey(keyCode: UInt32, modifiers: UInt32, id: UInt32) -> EventHotKeyRef? {
        let hotKeyID = EventHotKeyID(signature: OSType(0x50535459 /* 'PSTY' */), id: id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        if status == noErr {
            return ref
        } else {
            NSLog("[Pasty] RegisterEventHotKey failed: \(status)")
            return nil
        }
    }
}
