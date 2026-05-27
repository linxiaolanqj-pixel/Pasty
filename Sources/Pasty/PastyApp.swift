import AppKit
import SwiftUI

@main
struct PastyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
        } label: {
            Image(systemName: "tray.and.arrow.down")
        }
        .menuBarExtraStyle(.menu)
    }
}

struct MenuBarContent: View {
    var body: some View {
        Button("AI 归档选中文本  \(SettingsStore.shared.config.captureHotKey.displayName)") {
            CapturePanelController.shared.captureSelectionAndShow()
        }
        Divider()
        Button("打开设置…") {
            SettingsWindowController.shared.show()
        }
        Button("打开日志目录") {
            AppLogger.openLogsDirectory()
        }
        Button("打开配置文件") {
            KnowledgeCaptureService.shared.openConfigFile()
        }
        Button("辅助功能权限") {
            Permissions.openAccessibilitySettings()
        }
        Divider()
        Button("退出 Pasty") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        KnowledgeCaptureService.shared.ensureConfigFile()

        HotKeyManager.shared.register {
            CapturePanelController.shared.captureSelectionAndShow()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotKeyManager.shared.unregister()
    }
}
