import AppKit
import SwiftUI

@MainActor
final class ToastPresenter {
    static let shared = ToastPresenter()

    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    func showArchive(_ result: ArchiveResult) {
        let view = ArchiveToastView(result: result)
        show(content: AnyView(view), height: estimateHeight(for: result))
    }

    private func estimateHeight(for result: ArchiveResult) -> CGFloat {
        let baseHeight: CGFloat = 90
        let lineHeight: CGFloat = 22
        let count = max(0, min(result.summary.count, 5))
        return baseHeight + CGFloat(count) * lineHeight
    }

    private func show(content: AnyView, height: CGFloat) {
        let width: CGFloat = 480
        let hosting = NSHostingController(rootView: content)
        hosting.view.frame = NSRect(x: 0, y: 0, width: width, height: height)

        let p: NSPanel
        if let existing = panel {
            p = existing
            p.contentViewController = hosting
        } else {
            p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            p.ignoresMouseEvents = false
            p.contentViewController = hosting
            panel = p
        }

        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            let origin = NSPoint(
                x: frame.midX - width / 2,
                y: frame.minY + 120
            )
            p.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        }
        p.orderFrontRegardless()

        hideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.panel?.orderOut(nil)
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: work)
    }
}

private struct ArchiveToastView: View {
    let result: ArchiveResult

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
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
