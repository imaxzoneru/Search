import AppKit

/// Settings › Video › Float the video on its own › Another window covers it.
///
/// macOS says when a whole window is out of sight (`occlusionState`), never
/// how much of one. So a small clear window of Search's own rides over the
/// middle of the video, and clicks fall through it: once macOS says that one
/// is out of sight, whatever covers it reaches past the middle of the video.
/// No timer, and no other app's windows read.
@MainActor
final class CoverSensor {
    nonisolated static let key = "float.covered"
    /// Its share of the video's width and height: more than a point, so that
    /// a small window over the very middle doesn't count.
    nonisolated static let share = 0.125
    /// How long a change has to last: as a window opens, macOS can say
    /// covered and not covered in turn for half a second.
    static let settle: TimeInterval = 0.6

    /// Covered, or in sight again. Said once each way.
    var changed: ((Bool) -> Void)?

    private let pane: NSWindow = {
        let pane = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        pane.isOpaque = false
        pane.backgroundColor = .clear
        pane.hasShadow = false
        pane.ignoresMouseEvents = true
        pane.isReleasedWhenClosed = false
        pane.isExcludedFromWindowsMenu = true
        pane.animationBehavior = .none
        pane.collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
        pane.setAccessibilityElement(false)
        return pane
    }()
    private var ear: NSObjectProtocol?
    private var waiting: DispatchWorkItem?
    /// Seen where it is now: covered from the start, it says nothing.
    private var seen = false
    private var covered = false

    init() {
        ear = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification,
                                                     object: pane, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.look() }
        }
    }

    deinit {
        if let ear { NotificationCenter.default.removeObserver(ear) }
    }

    /// The middle of a video on screen, where the sensor goes.
    nonisolated static func middle(of video: CGRect) -> CGRect {
        video.insetBy(dx: video.width * (1 - share) / 2, dy: video.height * (1 - share) / 2)
    }

    /// Over the middle of `video`, in screen coordinates, on `window`.
    func put(over video: CGRect, on window: NSWindow) {
        pane.setFrame(Self.middle(of: video), display: false)
        if pane.parent !== window {
            pane.parent?.removeChildWindow(pane)
            window.addChildWindow(pane, ordered: .above)
        }
        look()
    }

    func remove() {
        waiting?.cancel()
        seen = false
        covered = false
        guard pane.parent != nil || pane.isVisible else { return }
        pane.parent?.removeChildWindow(pane)
        pane.orderOut(nil)
    }

    private func look() {
        waiting?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.settled() }
        waiting = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settle, execute: work)
    }

    private func settled() {
        guard pane.parent != nil else { return }
        let now = !pane.occlusionState.contains(.visible)
        if !now { seen = true }
        guard seen, now != covered, !(now && underOwn) else { return }
        covered = now
        changed?(now)
    }

    /// Under a menu, a card or a panel of Search's own rather than a window.
    private var underOwn: Bool {
        let middle = NSPoint(x: pane.frame.midX, y: pane.frame.midY)
        guard let top = NSApp.window(withWindowNumber: NSWindow.windowNumber(at: middle, belowWindowWithWindowNumber: 0)) else { return false }
        return !Browsers.all.contains { $0.window === top && top !== pane.parent }
    }
}
