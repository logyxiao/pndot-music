import Cocoa
import QuartzCore

private final class FloatingLyricsWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

final class FloatingLyricsWindowController: NSWindowController, NSWindowDelegate {
    static let shared = FloatingLyricsWindowController()

    private let defaultSize = NSSize(width: 760, height: 136)
    private lazy var lyricsView = FloatingLyricsView(controller: self)

    var isPinned: Bool {
        get { UserDefaults.standard.bool(forKey: AppDefaults.Keys.floatingLyricsPinned) }
        set {
            UserDefaults.standard.set(newValue, forKey: AppDefaults.Keys.floatingLyricsPinned)
            applyPinnedState()
            lyricsView.updatePinnedState()
        }
    }

    private init() {
        super.init(window: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showOrFocus() {
        if window == nil {
            createWindow()
        }
        guard let window else { return }
        enforceFixedSize()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        UserDefaults.standard.set(true, forKey: AppDefaults.Keys.floatingLyricsVisible)
        lyricsView.activate()
    }

    func restoreIfNeeded() {
        guard UserDefaults.standard.bool(forKey: AppDefaults.Keys.floatingLyricsVisible) else { return }
        showOrFocus()
    }

    func persistVisibilityState() {
        UserDefaults.standard.set(window?.isVisible == true, forKey: AppDefaults.Keys.floatingLyricsVisible)
    }

    func closeFloatingWindow() {
        lyricsView.deactivate()
        saveWindowFrame()
        UserDefaults.standard.set(false, forKey: AppDefaults.Keys.floatingLyricsVisible)
        close()
    }

    func togglePinned() {
        isPinned.toggle()
    }

    func windowDidMove(_ notification: Notification) {
        lyricsView.updateToolbarPlacement()
        saveWindowFrame()
    }

    func windowDidResize(_ notification: Notification) {
        enforceFixedSize()
        lyricsView.updateToolbarPlacement()
        saveWindowFrame()
    }

    func windowWillClose(_ notification: Notification) {
        lyricsView.deactivate()
        saveWindowFrame()
        UserDefaults.standard.set(false, forKey: AppDefaults.Keys.floatingLyricsVisible)
    }

    private func createWindow() {
        let frame = restoredFrame() ?? defaultFrame()
        let window = FloatingLyricsWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.text("player.floatingLyrics")
        window.contentView = lyricsView
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.minSize = defaultSize
        window.maxSize = defaultSize
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.delegate = self
        self.window = window
        applyPinnedState()
        enforceFixedSize()
    }

    private func applyPinnedState() {
        guard let window else { return }
        if isPinned {
            window.level = .statusBar
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        } else {
            window.level = .statusBar
            window.collectionBehavior = [.fullScreenAuxiliary, .stationary]
        }
    }

    private func restoredFrame() -> NSRect? {
        guard let rawFrame = UserDefaults.standard.string(forKey: AppDefaults.Keys.floatingLyricsFrame) else { return nil }
        let frame = NSRectFromString(rawFrame)
        guard frame.origin.x.isFinite,
              frame.origin.y.isFinite else {
            return nil
        }
        let fixedFrame = NSRect(origin: frame.origin, size: defaultSize)
        return frameOnVisibleScreen(fixedFrame)
    }

    private func defaultFrame() -> NSRect {
        let visibleFrame = NSScreen.main?.visibleFrame ?? NSScreen.screens.first?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(
            x: visibleFrame.midX - defaultSize.width / 2,
            y: visibleFrame.minY + visibleFrame.height * 0.22,
            width: defaultSize.width,
            height: defaultSize.height
        )
    }

    private func frameOnVisibleScreen(_ frame: NSRect) -> NSRect {
        let visibleFrames = NSScreen.screens.map(\.visibleFrame)
        guard visibleFrames.contains(where: { $0.intersects(frame) }) else {
            return defaultFrame()
        }
        return frame
    }

    private func saveWindowFrame() {
        guard let window else { return }
        UserDefaults.standard.set(NSStringFromRect(window.frame), forKey: AppDefaults.Keys.floatingLyricsFrame)
    }

    private func enforceFixedSize() {
        guard let window else { return }
        let frame = window.frame
        guard abs(frame.width - defaultSize.width) > 0.5 || abs(frame.height - defaultSize.height) > 0.5 else { return }
        window.setFrame(NSRect(origin: frame.origin, size: defaultSize), display: true)
    }
}

private final class FloatingLyricsView: NSView {
    private weak var controller: FloatingLyricsWindowController?
    private let audioPlayer = AudioPlayerController.shared
    private let lyricsStore = LyricsStore.shared
    private let currentLineView = FloatingKaraokeLyricLineView()
    private let toolbarContainer = NSVisualEffectView()
    private let pinButton = FloatingLyricsButton(symbol: "pin", fallbackSymbol: "pin.fill", toolTip: L10n.text("player.floating.pin"))
    private let playPauseButton = FloatingLyricsButton(symbol: "play.fill", toolTip: L10n.text("player.play"), filled: true)
    private var toolbarButtons: [FloatingLyricsButton] = []
    private var toolbarTopConstraint: NSLayoutConstraint?
    private var toolbarBottomConstraint: NSLayoutConstraint?
    private var lyricAboveToolbarConstraint: NSLayoutConstraint?
    private var lyricBelowToolbarConstraint: NSLayoutConstraint?
    private var trackingArea: NSTrackingArea?
    private var progressTimer: Timer?
    private var currentLineStart: TimeInterval = 0
    private var currentLineEnd: TimeInterval = 0
    private var currentLyricsLine: LyricsLine?

    private var lyricsTimeOffset: TimeInterval {
        UserDefaults.standard.double(forKey: AppDefaults.Keys.lyricsTimeOffset)
    }

    init(controller: FloatingLyricsWindowController) {
        self.controller = controller
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupContent()
        setupToolbar()
        NotificationCenter.default.addObserver(self, selector: #selector(playbackDidChange(_:)), name: .audioPlaybackDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(preferencesDidChange(_:)), name: .preferencesDidChange, object: nil)
        refresh()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        progressTimer?.invalidate()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            progressTimer?.invalidate()
            progressTimer = nil
        } else {
            startTimer()
        }
    }

    override func layout() {
        super.layout()
        updateTrackingAreas()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: nil
        )
        trackingArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        setToolbarVisible(true)
    }

    override func mouseExited(with event: NSEvent) {
        setToolbarVisible(false)
    }

    func refresh() {
        applyToolbarAppearance()
        updateToolbarPlacement()
        updatePinnedState()
        updateToolbarControls()
        updateLyricsText()
    }

    func activate() {
        startTimer()
        refresh()
    }

    func deactivate() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    func updateToolbarPlacement() {
        guard let window,
              let topConstraint = toolbarTopConstraint,
              let bottomConstraint = toolbarBottomConstraint,
              let lyricAboveToolbarConstraint,
              let lyricBelowToolbarConstraint else { return }
        let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSScreen.screens.first?.visibleFrame
        guard let visibleFrame else { return }
        let shouldShowBelowLyrics = window.frame.midY > visibleFrame.midY
        topConstraint.isActive = !shouldShowBelowLyrics
        bottomConstraint.isActive = shouldShowBelowLyrics
        lyricAboveToolbarConstraint.isActive = shouldShowBelowLyrics
        lyricBelowToolbarConstraint.isActive = !shouldShowBelowLyrics
    }

    func updatePinnedState() {
        let pinned = controller?.isPinned == true
        pinButton.image = NSImage(systemSymbolName: pinned ? "pin.fill" : "pin", accessibilityDescription: nil)
        pinButton.isAccent = pinned
        pinButton.updateToolTip(pinned ? L10n.text("player.floating.unpin") : L10n.text("player.floating.pin"))
        pinButton.applyAppearance()
    }

    private func setupContent() {
        currentLineView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(currentLineView)

        NSLayoutConstraint.activate([
            currentLineView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            currentLineView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
            currentLineView.heightAnchor.constraint(equalToConstant: 58)
        ])
    }

    private func setupToolbar() {
        toolbarContainer.material = .hudWindow
        toolbarContainer.blendingMode = .behindWindow
        toolbarContainer.state = .active
        toolbarContainer.alphaValue = 0
        toolbarContainer.wantsLayer = true
        toolbarContainer.layer?.cornerRadius = 21
        toolbarContainer.layer?.masksToBounds = true
        toolbarContainer.layer?.borderWidth = 1
        toolbarContainer.translatesAutoresizingMaskIntoConstraints = false
        applyToolbarAppearance()
        addSubview(toolbarContainer)

        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        toolbarContainer.addSubview(stack)

        pinButton.target = self
        pinButton.action = #selector(pinPressed(_:))
        let previous = toolbarButton(symbol: "backward.fill", tooltip: L10n.text("player.previous"), action: #selector(previousPressed(_:)))
        let rewind = toolbarButton(symbol: "gobackward.15", fallback: "gobackward", tooltip: L10n.text("player.floating.rewind"), action: #selector(rewindPressed(_:)))
        playPauseButton.target = self
        playPauseButton.action = #selector(playPausePressed(_:))
        let forward = toolbarButton(symbol: "goforward.15", fallback: "goforward", tooltip: L10n.text("player.floating.forward"), action: #selector(forwardPressed(_:)))
        let next = toolbarButton(symbol: "forward.fill", tooltip: L10n.text("player.next"), action: #selector(nextPressed(_:)))
        let close = toolbarButton(symbol: "xmark", tooltip: L10n.text("player.floating.close"), action: #selector(closePressed(_:)))

        toolbarButtons = [pinButton, previous, rewind, playPauseButton, forward, next, close]
        toolbarButtons.forEach { stack.addArrangedSubview($0) }

        let toolbarTopConstraint = toolbarContainer.topAnchor.constraint(equalTo: topAnchor, constant: 8)
        let toolbarBottomConstraint = toolbarContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        let lyricAboveToolbarConstraint = currentLineView.bottomAnchor.constraint(equalTo: toolbarContainer.topAnchor, constant: -8)
        let lyricBelowToolbarConstraint = currentLineView.topAnchor.constraint(equalTo: toolbarContainer.bottomAnchor, constant: 8)
        self.toolbarTopConstraint = toolbarTopConstraint
        self.toolbarBottomConstraint = toolbarBottomConstraint
        self.lyricAboveToolbarConstraint = lyricAboveToolbarConstraint
        self.lyricBelowToolbarConstraint = lyricBelowToolbarConstraint

        NSLayoutConstraint.activate([
            toolbarContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
            toolbarContainer.widthAnchor.constraint(equalToConstant: 286),
            toolbarContainer.heightAnchor.constraint(equalToConstant: 42),
            toolbarTopConstraint,
            lyricBelowToolbarConstraint,

            stack.leadingAnchor.constraint(equalTo: toolbarContainer.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: toolbarContainer.trailingAnchor, constant: -8),
            stack.centerYAnchor.constraint(equalTo: toolbarContainer.centerYAnchor),
            stack.heightAnchor.constraint(equalToConstant: 32)
        ])
        updateToolbarPlacement()
    }

    private func toolbarButton(symbol: String, fallback: String? = nil, tooltip: String, action: Selector) -> FloatingLyricsButton {
        let button = FloatingLyricsButton(symbol: symbol, fallbackSymbol: fallback, toolTip: tooltip)
        button.target = self
        button.action = action
        return button
    }

    private func applyToolbarAppearance() {
        toolbarContainer.material = Palette.isDark ? .hudWindow : .headerView
        toolbarContainer.layer?.backgroundColor = Palette.background.withAlphaComponent(Palette.isDark ? 0.76 : 0.84).cgColor
        toolbarContainer.layer?.borderColor = Palette.outline.withAlphaComponent(Palette.isDark ? 0.22 : 0.28).cgColor
        toolbarContainer.layer?.shadowOpacity = 0
        toolbarContainer.layer?.shadowRadius = 0
        toolbarContainer.layer?.shadowOffset = .zero
        toolbarButtons.forEach { $0.applyAppearance() }
    }

    private func startTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(progressTimer!, forMode: .common)
    }

    private func tick() {
        updateToolbarControls()
        updateLyricsText()
    }

    private func updateToolbarControls() {
        playPauseButton.image = NSImage(systemSymbolName: audioPlayer.isPlaying ? "pause.fill" : "play.fill", accessibilityDescription: nil)
        playPauseButton.updateToolTip(audioPlayer.isPlaying ? L10n.text("player.pause") : L10n.text("player.play"))
    }

    private func updateLyricsText() {
        guard let track = audioPlayer.currentTrack else {
            currentLyricsLine = nil
            currentLineView.configure(text: L10n.text("player.lyrics.empty.title"), revealProgress: 0, muted: true)
            return
        }

        if let error = audioPlayer.errorMessage {
            currentLyricsLine = nil
            currentLineView.configure(text: error, revealProgress: 0, muted: true)
            return
        }

        guard let document = lyricsStore.lyrics(for: track) else {
            currentLyricsLine = nil
            currentLineView.configure(text: L10n.text("player.lyrics.none.title"), revealProgress: 0, muted: true)
            return
        }

        guard let activeIndex = document.activeLineIndex(at: currentLyricsTime()),
              document.lines.indices.contains(activeIndex) else {
            currentLyricsLine = nil
            currentLineView.configure(text: track.title, revealProgress: 0, muted: true)
            return
        }

        let activeLine = document.lines[activeIndex]
        if currentLyricsLine != activeLine {
            let nextTime = document.lines.indices.contains(activeIndex + 1) ? document.lines[activeIndex + 1].time : audioPlayer.duration
            currentLineStart = activeLine.time
            currentLineEnd = normalizedLyricsEndTime(start: activeLine.time, candidateEnd: nextTime, text: activeLine.text)
            currentLyricsLine = activeLine
        }
        currentLineView.configure(text: activeLine.text, revealProgress: revealProgress(), muted: false)
    }

    private func currentLyricsTime() -> TimeInterval {
        max(0, audioPlayer.currentTime + lyricsTimeOffset)
    }

    private func revealProgress() -> CGFloat {
        guard let currentLyricsLine else { return 0 }
        return LyricsTiming.revealProgress(for: currentLyricsLine, at: currentLyricsTime(), end: currentLineEnd)
    }

    private func normalizedLyricsEndTime(start: TimeInterval, candidateEnd: TimeInterval, text: String) -> TimeInterval {
        LyricsTiming.normalizedEndTime(start: start, candidateEnd: candidateEnd, text: text)
    }

    private func setToolbarVisible(_ visible: Bool) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            toolbarContainer.animator().alphaValue = visible ? 1 : 0
        }
    }

    @objc private func playbackDidChange(_ notification: Notification) {
        refresh()
    }

    @objc private func preferencesDidChange(_ notification: Notification) {
        refresh()
    }

    @objc private func pinPressed(_ sender: NSButton) {
        controller?.togglePinned()
    }

    @objc private func previousPressed(_ sender: NSButton) {
        audioPlayer.playPrevious()
    }

    @objc private func nextPressed(_ sender: NSButton) {
        audioPlayer.playNext()
    }

    @objc private func rewindPressed(_ sender: NSButton) {
        audioPlayer.seek(by: -15)
    }

    @objc private func forwardPressed(_ sender: NSButton) {
        audioPlayer.seek(by: 15)
    }

    @objc private func playPausePressed(_ sender: NSButton) {
        audioPlayer.togglePlayPause()
    }

    @objc private func closePressed(_ sender: NSButton) {
        controller?.closeFloatingWindow()
    }
}

private final class FloatingKaraokeLyricLineView: NSView {
    private(set) var text = ""
    private var revealProgress: CGFloat = 0
    private var isMuted = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, revealProgress: CGFloat, muted: Bool) {
        let progress = max(0, min(1, revealProgress))
        guard self.text != text || abs(self.revealProgress - progress) > 0.002 || isMuted != muted else { return }
        self.text = text
        self.revealProgress = progress
        self.isMuted = muted
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !text.isEmpty else { return }

        let font = NSFont.systemFont(ofSize: 30, weight: .semibold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail

        let baseColor = isMuted ? NSColor.white.withAlphaComponent(0.58) : NSColor.white.withAlphaComponent(0.62)
        let highlightColor = isMuted ? NSColor.white.withAlphaComponent(0.78) : NSColor(hex: 0x81efd9)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.72)
        shadow.shadowBlurRadius = 12
        shadow.shadowOffset = NSSize(width: 0, height: -1)

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: baseColor,
            .paragraphStyle: paragraph,
            .shadow: shadow
        ]
        let highlightAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: highlightColor,
            .paragraphStyle: paragraph,
            .shadow: shadow
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let highlighted = NSAttributedString(string: text, attributes: highlightAttributes)
        let textSize = attributed.size()
        let drawRect = NSRect(
            x: 0,
            y: max(0, bounds.midY - textSize.height / 2),
            width: bounds.width,
            height: textSize.height + 4
        )
        attributed.draw(in: drawRect)

        guard revealProgress > 0 else { return }
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: bounds.width * revealProgress, height: bounds.height)).addClip()
        highlighted.draw(in: drawRect)
        NSGraphicsContext.restoreGraphicsState()
    }
}

private final class FloatingLyricsButton: PointingButton {
    var isAccent = false
    private let isFilledStyle: Bool
    private var trackingArea: NSTrackingArea?
    private var isHovered = false

    init(symbol: String, fallbackSymbol: String? = nil, toolTip: String, filled: Bool = false) {
        self.isFilledStyle = filled
        super.init(frame: .zero)
        title = ""
        updateToolTip(toolTip)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            ?? fallbackSymbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        imagePosition = .imageOnly
        isBordered = false
        bezelStyle = .regularSquare
        wantsLayer = true
        layer?.cornerRadius = 16
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 32).isActive = true
        heightAnchor.constraint(equalToConstant: 32).isActive = true
        applyAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateToolTip(_ text: String) {
        toolTip = text
        setAccessibilityLabel(text)
    }

    func applyAppearance() {
        contentTintColor = (isHovered || isAccent || isFilledStyle) ? Palette.primary : Palette.secondaryText
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.borderWidth = 0
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: nil
        )
        trackingArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        isHovered = true
        applyAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        isHovered = false
        applyAppearance()
    }
}
