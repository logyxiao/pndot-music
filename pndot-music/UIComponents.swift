import Cocoa

final class StyledSearchField: NSView, NSTextFieldDelegate {
    private var isFieldFocused = false
    private let iconView = NSImageView()
    private let textField = NSTextField()
    private let clearButton = PointingButton()
    private let placeholder: String
    private let onChange: (String) -> Void

    init(placeholder: String, text: String = "", onChange: @escaping (String) -> Void = { _ in }) {
        self.placeholder = placeholder
        self.onChange = onChange
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = 9
        layer?.masksToBounds = false
        translatesAutoresizingMaskIntoConstraints = false

        iconView.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        textField.delegate = self
        textField.font = .systemFont(ofSize: 12, weight: .regular)
        textField.isBordered = false
        textField.isBezeled = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.lineBreakMode = .byTruncatingTail
        textField.cell?.usesSingleLineMode = true
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        textField.stringValue = text
        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(textField)

        clearButton.title = ""
        clearButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: nil)
        clearButton.imagePosition = .imageOnly
        clearButton.isBordered = false
        clearButton.bezelStyle = .regularSquare
        clearButton.target = self
        clearButton.action = #selector(clearSearch)
        clearButton.toolTip = L10n.text("search.clear")
        clearButton.translatesAutoresizingMaskIntoConstraints = false
        clearButton.isHidden = text.isEmpty
        addSubview(clearButton)

        heightAnchor.constraint(equalToConstant: 32).isActive = true
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),

            clearButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            clearButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            clearButton.widthAnchor.constraint(equalToConstant: 20),
            clearButton.heightAnchor.constraint(equalToConstant: 20),

            textField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 7),
            textField.trailingAnchor.constraint(equalTo: clearButton.leadingAnchor, constant: -4),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
            textField.heightAnchor.constraint(equalToConstant: 18)
        ])

        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: 32)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(textField)
    }

    func controlTextDidBeginEditing(_ obj: Notification) {
        isFieldFocused = true
        updateAppearance()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        isFieldFocused = false
        updateAppearance()
    }

    func controlTextDidChange(_ obj: Notification) {
        clearButton.isHidden = textField.stringValue.isEmpty
        onChange(textField.stringValue)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    @objc private func clearSearch() {
        textField.stringValue = ""
        clearButton.isHidden = true
        onChange("")
        window?.makeFirstResponder(textField)
    }

    private func updateAppearance() {
        let accent = NSColor.keyboardFocusIndicatorColor
        let idleBackground = NSColor.clear
        let focusedBackground = NSColor.clear
        let idleBorder = NSColor.clear

        textField.textColor = Palette.text
        textField.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .regular),
                .foregroundColor: Palette.secondaryText.withAlphaComponent(Palette.isDark ? 0.58 : 0.52)
            ]
        )
        iconView.contentTintColor = isFieldFocused ? accent : Palette.secondaryText.withAlphaComponent(0.66)
        clearButton.contentTintColor = Palette.secondaryText.withAlphaComponent(0.48)
        layer?.backgroundColor = (isFieldFocused ? focusedBackground : idleBackground).cgColor
        layer?.borderWidth = 0
        layer?.borderColor = (isFieldFocused ? accent.withAlphaComponent(0.82) : idleBorder).cgColor
        layer?.shadowColor = NSColor.clear.cgColor
        layer?.shadowOpacity = 0
        layer?.shadowRadius = isFieldFocused ? 5 : 0
        layer?.shadowOffset = .zero
    }
}

final class EmptyStateView: NSView {
    init(icon: String, title: String, subtitle: String, actions: [NSView] = []) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        let iconWrap = RoundedView(fillColor: Palette.primaryContainer.withAlphaComponent(0.16), cornerRadius: 22)
        iconWrap.translatesAutoresizingMaskIntoConstraints = false
        let iconView = NSImageView(image: NSImage(systemSymbolName: icon, accessibilityDescription: nil) ?? NSImage())
        iconView.contentTintColor = Palette.primary
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.addSubview(iconView)

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 22, weight: .semibold)
        titleLabel.textColor = Palette.text
        titleLabel.alignment = .center
        titleLabel.maximumNumberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = NSTextField(labelWithString: subtitle)
        subtitleLabel.font = .systemFont(ofSize: 13, weight: .regular)
        subtitleLabel.textColor = Palette.secondaryText
        subtitleLabel.alignment = .center
        subtitleLabel.maximumNumberOfLines = 2
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        stack.addArrangedSubview(iconWrap)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(subtitleLabel)

        if !actions.isEmpty {
            let actionStack = NSStackView()
            actionStack.orientation = .horizontal
            actionStack.alignment = .centerY
            actionStack.spacing = 10
            actions.forEach { actionStack.addArrangedSubview($0) }
            stack.addArrangedSubview(actionStack)
        }

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 430),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            iconWrap.widthAnchor.constraint(equalToConstant: 72),
            iconWrap.heightAnchor.constraint(equalToConstant: 72),
            iconView.widthAnchor.constraint(equalToConstant: 31),
            iconView.heightAnchor.constraint(equalToConstant: 31),
            iconView.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
            subtitleLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 360)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}

final class KaraokeLyricLineView: NSView {
    let text: String
    private var isActiveLine: Bool
    private var distanceFromActive: Int
    private var revealProgress: CGFloat
    private let fixedHeight: CGFloat = 48

    init(text: String, active: Bool, distanceFromActive: Int, revealProgress: CGFloat = 0) {
        self.text = text
        self.isActiveLine = active
        self.distanceFromActive = distanceFromActive
        self.revealProgress = max(0, min(1, revealProgress))
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: fixedHeight).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(active: Bool, distanceFromActive: Int) {
        guard active != isActiveLine || distanceFromActive != self.distanceFromActive else { return }
        isActiveLine = active
        self.distanceFromActive = distanceFromActive
        needsDisplay = true
    }

    func updateRevealProgress(_ progress: CGFloat) {
        let value = max(0, min(1, progress))
        guard abs(value - revealProgress) > 0.003 else { return }
        revealProgress = value
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let baseFontSize: CGFloat = isActiveLine ? 22 : (distanceFromActive == 1 ? 16 : 14)
        let fontWeight: NSFont.Weight = isActiveLine ? .semibold : .regular
        let font = fittedFont(baseSize: baseFontSize, weight: fontWeight, maxWidth: bounds.width - 20)
        let baseAlpha: CGFloat
        if isActiveLine {
            baseAlpha = Palette.isDark ? 0.5 : 0.42
        } else {
            baseAlpha = distanceFromActive == 1 ? 0.72 : 0.46
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: Palette.secondaryText.withAlphaComponent(baseAlpha),
            .paragraphStyle: paragraph
        ]
        let highlightAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: Palette.primary,
            .paragraphStyle: paragraph
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let highlighted = NSAttributedString(string: text, attributes: highlightAttributes)
        let textSize = attributed.size()
        let textWidth = min(textSize.width, max(0, bounds.width - 20))
        let origin = NSPoint(
            x: max(10, bounds.midX - textWidth / 2),
            y: max(0, bounds.midY - textSize.height / 2)
        )
        attributed.draw(at: origin)

        guard isActiveLine, revealProgress > 0 else { return }
        NSGraphicsContext.saveGraphicsState()
        let clipRect = NSRect(
            x: origin.x,
            y: 0,
            width: textWidth * revealProgress,
            height: bounds.height
        )
        NSBezierPath(rect: clipRect).addClip()
        highlighted.draw(at: origin)
        NSGraphicsContext.restoreGraphicsState()
    }

    private func fittedFont(baseSize: CGFloat, weight: NSFont.Weight, maxWidth: CGFloat) -> NSFont {
        guard maxWidth > 24 else {
            return .systemFont(ofSize: baseSize, weight: weight)
        }

        var size = baseSize
        while size > (isActiveLine ? 15 : 12) {
            let font = NSFont.systemFont(ofSize: size, weight: weight)
            let measured = (text as NSString).size(withAttributes: [.font: font]).width
            if measured <= maxWidth {
                return font
            }
            size -= 0.5
        }
        return .systemFont(ofSize: size, weight: weight)
    }
}

final class DoubleClickTrackRow: NSView {
    let track: MusicTrack
    let queue: [MusicTrack]
    private weak var target: AnyObject?
    private let action: Selector?

    init(content: NSView, track: MusicTrack, queue: [MusicTrack], target: AnyObject?, action: Selector?) {
        self.track = track
        self.queue = queue
        self.target = target
        self.action = action
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        translatesAutoresizingMaskIntoConstraints = false

        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.topAnchor.constraint(equalTo: topAnchor),
            content.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = Palette.primaryContainer.withAlphaComponent(Palette.isDark ? 0.12 : 0.1).cgColor
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount >= 2, let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }
}

final class DoubleClickQueueRow: NSView {
    let track: MusicTrack
    private weak var target: AnyObject?
    private let action: Selector?

    init(content: NSView, track: MusicTrack, target: AnyObject?, action: Selector?) {
        self.track = track
        self.target = target
        self.action = action
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        translatesAutoresizingMaskIntoConstraints = false

        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.topAnchor.constraint(equalTo: topAnchor),
            content.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount >= 2, let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }
}

final class PlayerSlider: NSView {
    private weak var target: AnyObject?
    private let action: Selector?
    private let trackHeight: CGFloat

    var value: CGFloat {
        didSet {
            value = max(0, min(1, value))
            needsDisplay = true
        }
    }

    init(value: CGFloat, trackHeight: CGFloat = 5, toolTip: String? = nil, target: AnyObject?, action: Selector?) {
        self.value = max(0, min(1, value))
        self.trackHeight = trackHeight
        self.target = target
        self.action = action
        super.init(frame: .zero)

        self.toolTip = toolTip
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 18).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let thumbSize: CGFloat = 10
        let trackInset = thumbSize / 2
        let trackWidth = max(0, bounds.width - trackInset * 2)
        let centerY = bounds.midY
        let trackRect = NSRect(
            x: trackInset,
            y: centerY - trackHeight / 2,
            width: trackWidth,
            height: trackHeight
        )
        let fillWidth = trackWidth * max(0, min(1, value))
        let fillRect = NSRect(
            x: trackRect.minX,
            y: trackRect.minY,
            width: fillWidth,
            height: trackHeight
        )
        let thumbX = trackRect.minX + fillWidth
        let thumbRect = NSRect(
            x: thumbX - thumbSize / 2,
            y: centerY - thumbSize / 2,
            width: thumbSize,
            height: thumbSize
        )

        Palette.secondaryText.withAlphaComponent(Palette.isDark ? 0.24 : 0.18).setFill()
        NSBezierPath(roundedRect: trackRect, xRadius: trackHeight / 2, yRadius: trackHeight / 2).fill()

        Palette.primary.setFill()
        NSBezierPath(roundedRect: fillRect, xRadius: trackHeight / 2, yRadius: trackHeight / 2).fill()
        NSBezierPath(ovalIn: thumbRect).fill()
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        updateValue(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        updateValue(with: event)
    }

    private func updateValue(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let thumbInset: CGFloat = 5
        let usableWidth = max(bounds.width - thumbInset * 2, 1)
        value = max(0, min(1, (point.x - thumbInset) / usableWidth))
        guard let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }
}
