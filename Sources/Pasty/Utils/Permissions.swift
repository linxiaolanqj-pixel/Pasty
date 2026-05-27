import AppKit
import ApplicationServices

/// 辅助功能权限工具。
/// "自动粘贴"功能（CGEvent 模拟 ⌘V）需要这个权限，其他功能不需要。
enum Permissions {
    /// 当前是否已被授权辅助功能权限。
    static var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// 弹出系统授权对话框（首次会引导到系统设置）。
    @discardableResult
    static func promptAccessibility() -> Bool {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let opts: CFDictionary = [key: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(opts)
    }

    /// 直接打开"辅助功能"设置面板。
    static func openAccessibilitySettings() {
        let urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}
