import AppKit
import SwiftUI

@MainActor
final class ToastPresenter {
    static let shared = ToastPresenter()

    private var windows: [NSWindow] = []

    private init() {}

    func showArchive(_ result: ArchiveResult) {
        let view = ArchiveToastView(result: result)
        let width: CGFloat = 480
        let height = estimateHeight(for: result)

        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = false
        window.alphaValue = 0

        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        window.contentView = hosting

        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            let origin = NSPoint(
                x: frame.midX - width / 2,
                y: frame.minY + 120
            )
            window.setFrameOrigin(origin)
        }
        window.orderFrontRegardless()
        windows.append(window)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            window.animator().alphaValue = 1
        })

        DispatchQueue.main.asyncAfter(deadline: .now() + 5.5) { [weak self, weak window] in
            guard let window else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.3
                window.animator().alphaValue = 0
            }, completionHandler: {
                Task { @MainActor in
                    window.orderOut(nil)
                    self?.windows.removeAll(where: { $0 === window })
                }
            })
        }
    }

    private func estimateHeight(for result: ArchiveResult) -> CGFloat {
        let baseHeight: CGFloat = 90
        let lineHeight: CGFloat = 22
        let count = max(0, min(result.summary.count, 5))
        return baseHeight + CGFloat(count) * lineHeight
    }
}

private struct ArchiveToastView: View {
    let result: ArchiveResult

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.system(size: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text(headline)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if !result.summary.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(result.summary.prefix(5).enumerated()), id: \.offset) { index, item in
                            Text("\(index + 1). \(item)")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            Button {
                NSWorkspace.shared.open(result.destination)
            } label: {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)
            .help("打开文件")
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
        )
        .padding(8)
    }

    private var headline: String {
        let path = result.destination.path
        if result.summary.isEmpty {
            return "已补充到 \(path)"
        }
        return "已补充到 \(path)，新增了「\(result.title)」完整章节，内容包括："
    }
}
