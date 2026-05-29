import Cocoa

class RoundedView: NSView {
    var fillColor: NSColor {
        didSet { layer?.backgroundColor = fillColor.cgColor }
    }

    var cornerRadius: CGFloat {
        didSet { layer?.cornerRadius = cornerRadius }
    }

    init(fillColor: NSColor, cornerRadius: CGFloat = 8) {
        self.fillColor = fillColor
        self.cornerRadius = cornerRadius
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = fillColor.cgColor
        layer?.cornerRadius = cornerRadius
        layer?.masksToBounds = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class GradientCoverView: NSView {
    private let colors: [NSColor]

    init(colors: [NSColor]) {
        self.colors = colors
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.masksToBounds = true
        shadow = NSShadow()
        shadow?.shadowColor = NSColor.black.withAlphaComponent(0.12)
        shadow?.shadowBlurRadius = 18
        shadow?.shadowOffset = NSSize(width: 0, height: -6)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let gradient = NSGradient(colors: colors) ?? NSGradient(colors: [Palette.primaryContainer, Palette.primary])!
        gradient.draw(in: bounds, angle: 135)

        NSColor.white.withAlphaComponent(0.18).setFill()
        NSBezierPath(ovalIn: bounds.insetBy(dx: bounds.width * 0.18, dy: bounds.height * 0.18)).fill()

        NSColor.black.withAlphaComponent(0.08).setFill()
        let lower = NSRect(x: bounds.width * 0.18, y: bounds.height * -0.18, width: bounds.width * 0.92, height: bounds.height * 0.72)
        NSBezierPath(ovalIn: lower).fill()
    }
}

class PointingButton: NSButton {
    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }
}

final class NonInteractiveStackView: NSStackView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

final class ActionButton: PointingButton {
    init(title: String, symbol: String, selected: Bool, target: AnyObject?, action: Selector?, minWidth: CGFloat? = nil) {
        super.init(frame: .zero)
        self.title = ""
        self.toolTip = title
        self.target = target
        self.action = action
        imagePosition = .noImage
        isBordered = false
        bezelStyle = .regularSquare
        wantsLayer = true
        layer?.cornerRadius = 17
        layer?.backgroundColor = (selected ? Palette.primary : Palette.surface.withAlphaComponent(0.82)).cgColor
        layer?.borderWidth = selected ? 0 : 1
        layer?.borderColor = Palette.outline.withAlphaComponent(0.35).cgColor
        setButtonType(.momentaryPushIn)
        translatesAutoresizingMaskIntoConstraints = false

        let iconView = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: title) ?? NSImage())
        iconView.contentTintColor = selected ? .white : Palette.text
        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleField = NSTextField(labelWithString: title)
        titleField.font = .systemFont(ofSize: 12, weight: .semibold)
        titleField.textColor = selected ? .white : Palette.text
        titleField.lineBreakMode = .byTruncatingTail
        titleField.maximumNumberOfLines = 1
        titleField.translatesAutoresizingMaskIntoConstraints = false

        let content = NonInteractiveStackView()
        content.orientation = .horizontal
        content.alignment = .centerY
        content.spacing = 7
        content.translatesAutoresizingMaskIntoConstraints = false
        content.addArrangedSubview(iconView)
        content.addArrangedSubview(titleField)
        addSubview(content)

        heightAnchor.constraint(equalToConstant: 34).isActive = true
        widthAnchor.constraint(greaterThanOrEqualToConstant: minWidth ?? (selected ? 132 : 118)).isActive = true
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 15),
            iconView.heightAnchor.constraint(equalToConstant: 15),
            content.centerXAnchor.constraint(equalTo: centerXAnchor),
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class SymbolButton: PointingButton {
    private static let filledAnimationStartTime = CACurrentMediaTime()
    private let filled: Bool
    private var symbol: String
    private let pointSize: CGFloat
    private let tint: NSColor
    private var animationStartTime = CACurrentMediaTime()
    private var animationTimer: Timer?

    init(symbol: String, pointSize: CGFloat = 18, tint: NSColor = Palette.secondaryText, filled: Bool = false, toolTip: String? = nil, target: AnyObject? = nil, action: Selector? = nil) {
        self.filled = filled
        self.symbol = symbol
        self.pointSize = pointSize
        self.tint = tint
        super.init(frame: .zero)
        title = ""
        self.toolTip = toolTip
        imagePosition = .noImage
        isBordered = false
        self.target = target
        self.action = action
        contentTintColor = tint
        wantsLayer = true
        layer?.cornerRadius = filled ? 24 : 10
        layer?.backgroundColor = NSColor.clear.cgColor
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: filled ? 48 : 36).isActive = true
        heightAnchor.constraint(equalToConstant: filled ? 48 : 36).isActive = true

        if filled {
            startLiquidAnimation()
        } else {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            imagePosition = .imageOnly
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateSymbol(_ symbol: String, toolTip: String? = nil) {
        guard filled else {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            self.toolTip = toolTip
            return
        }
        self.symbol = symbol
        self.toolTip = toolTip
        needsDisplay = true
    }

    deinit {
        animationTimer?.invalidate()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            animationTimer?.invalidate()
            animationTimer = nil
        } else if filled, animationTimer == nil {
            startLiquidAnimation()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard filled else { return }

        let elapsed = CACurrentMediaTime() - Self.filledAnimationStartTime
        let beat = (sin(elapsed * 1.8) + 1) / 2
        let scale = CGFloat(1 + beat * 0.04)
        let blobRect = bounds.insetBy(dx: 5.4 - beat * 0.8, dy: 5.4 - beat * 0.8)
        let width = blobRect.width * scale
        let height = blobRect.height * CGFloat(1 + sin(elapsed * 1.35) * 0.025)
        let buttonRect = NSRect(
            x: bounds.midX - width / 2,
            y: bounds.midY - height / 2,
            width: width,
            height: height
        )
        let blobPath = organicBlobPath(in: buttonRect, elapsed: elapsed, intensity: 1)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = Palette.primary.withAlphaComponent(Palette.isDark ? 0.22 : 0.14)
        shadow.shadowBlurRadius = 8
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        shadow.set()
        Palette.primaryContainer.setFill()
        blobPath.fill()
        NSGraphicsContext.restoreGraphicsState()

        Palette.primary.withAlphaComponent(Palette.isDark ? 0.32 : 0.2).setStroke()
        blobPath.lineWidth = 1
        blobPath.stroke()

        let image = tintedSymbolImage(symbol: symbol, color: Palette.isDark ? Palette.background : Palette.primary)
        let imageSize = NSSize(width: pointSize + 4, height: pointSize + 4)
        let imageRect = NSRect(
            x: bounds.midX - imageSize.width / 2 + (symbol.contains("play") ? 1.5 : 0),
            y: bounds.midY - imageSize.height / 2,
            width: imageSize.width,
            height: imageSize.height
        )
        image.draw(in: imageRect, from: .zero, operation: .sourceOver, fraction: 1)
    }

    private func tintedSymbolImage(symbol: String, color: NSColor) -> NSImage {
        guard let baseImage = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) else { return NSImage() }
        let image = baseImage.copy() as? NSImage ?? baseImage
        image.lockFocus()
        color.set()
        NSRect(origin: .zero, size: image.size).fill(using: .sourceAtop)
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private func organicBlobPath(in rect: NSRect, elapsed: TimeInterval, intensity: Double) -> NSBezierPath {
        let center = NSPoint(x: rect.midX, y: rect.midY)
        let baseRadiusX = rect.width / 2
        let baseRadiusY = rect.height / 2
        let points = 16
        let path = NSBezierPath()
        var anchors: [NSPoint] = []

        for index in 0..<points {
            let angle = Double(index) / Double(points) * Double.pi * 2
            let wave = sin(angle * 3 + elapsed * 0.82) * 0.058 + cos(angle * 5 - elapsed * 0.68) * 0.032
            let radius = 1 + CGFloat(wave * intensity)
            anchors.append(NSPoint(
                x: center.x + cos(angle) * baseRadiusX * radius,
                y: center.y + sin(angle) * baseRadiusY * radius
            ))
        }

        guard let first = anchors.first else { return path }
        path.move(to: first)
        for index in 0..<anchors.count {
            let current = anchors[index]
            let next = anchors[(index + 1) % anchors.count]
            let previous = anchors[(index - 1 + anchors.count) % anchors.count]
            let following = anchors[(index + 2) % anchors.count]
            let controlScale: CGFloat = 0.16
            let control1 = NSPoint(
                x: current.x + (next.x - previous.x) * controlScale,
                y: current.y + (next.y - previous.y) * controlScale
            )
            let control2 = NSPoint(
                x: next.x - (following.x - current.x) * controlScale,
                y: next.y - (following.y - current.y) * controlScale
            )
            path.curve(to: next, controlPoint1: control1, controlPoint2: control2)
        }
        path.close()
        return path
    }

    private func startLiquidAnimation() {
        animationStartTime = CACurrentMediaTime()
        animationTimer?.invalidate()
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 24.0, repeats: true) { [weak self] _ in
            self?.needsDisplay = true
        }
        if let animationTimer {
            RunLoop.main.add(animationTimer, forMode: .common)
        }
    }
}

final class DisabledSymbolButton: NSButton {
    init(symbol: String, pointSize: CGFloat = 18, tint: NSColor = Palette.secondaryText, filled: Bool = false) {
        super.init(frame: .zero)
        title = ""
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        imagePosition = .imageOnly
        isBordered = false
        isEnabled = false
        contentTintColor = tint.withAlphaComponent(filled ? 0.82 : 0.42)
        wantsLayer = true
        layer?.cornerRadius = filled ? 20 : 10
        layer?.backgroundColor = filled ? Palette.surfaceHigh.withAlphaComponent(0.7).cgColor : NSColor.clear.cgColor
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: filled ? 40 : 34).isActive = true
        heightAnchor.constraint(equalToConstant: filled ? 40 : 34).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class SidebarNavButton: PointingButton {
    private let iconView = NSImageView()
    private let titleField = NSTextField(labelWithString: "")
    private let symbol: String
    private let displayTitle: String

    var isSelectedPage = false {
        didSet { applySelection() }
    }

    init(symbol: String, title: String, tag: Int, target: AnyObject?, action: Selector?) {
        self.symbol = symbol
        self.displayTitle = title
        super.init(frame: .zero)
        self.title = ""
        self.toolTip = displayTitle
        self.tag = tag
        self.target = target
        self.action = action

        isBordered = false
        bezelStyle = .regularSquare
        imagePosition = .noImage
        wantsLayer = true
        layer?.cornerRadius = 9
        translatesAutoresizingMaskIntoConstraints = false

        iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: displayTitle)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        titleField.stringValue = displayTitle
        titleField.font = .systemFont(ofSize: 12, weight: .semibold)
        titleField.translatesAutoresizingMaskIntoConstraints = false

        let stack = NonInteractiveStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleField)
        addSubview(stack)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 178),
            heightAnchor.constraint(equalToConstant: 34),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        applySelection()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func applySelection() {
        let color = isSelectedPage ? Palette.primary : Palette.secondaryText
        layer?.backgroundColor = isSelectedPage ? Palette.primaryContainer.withAlphaComponent(0.18).cgColor : NSColor.clear.cgColor
        iconView.contentTintColor = color
        titleField.textColor = color
        iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: displayTitle)
        titleField.stringValue = displayTitle
    }
}

final class SidebarTreeButton: PointingButton {
    private let iconView = NSImageView()
    private let titleField = NSTextField(labelWithString: "")
    private let symbol: String
    private let displayTitle: String
    private let isSelectedItem: Bool

    init(symbol: String, title: String, tag: Int, selected: Bool = false, target: AnyObject?, action: Selector?) {
        self.symbol = symbol
        self.displayTitle = title
        self.isSelectedItem = selected
        super.init(frame: .zero)
        self.title = ""
        self.toolTip = displayTitle
        self.tag = tag
        self.target = target
        self.action = action

        isBordered = false
        bezelStyle = .regularSquare
        imagePosition = .noImage
        wantsLayer = true
        layer?.cornerRadius = 7
        translatesAutoresizingMaskIntoConstraints = false

        iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleField.stringValue = title
        titleField.font = .systemFont(ofSize: 11, weight: .medium)
        titleField.lineBreakMode = .byTruncatingTail
        titleField.maximumNumberOfLines = 1
        titleField.translatesAutoresizingMaskIntoConstraints = false

        let stack = NonInteractiveStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleField)
        addSubview(stack)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 166),
            heightAnchor.constraint(equalToConstant: 26),
            iconView.widthAnchor.constraint(equalToConstant: 11),
            iconView.heightAnchor.constraint(equalToConstant: 11),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        applySelection()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func applySelection() {
        let color = isSelectedItem ? Palette.primary : Palette.secondaryText.withAlphaComponent(0.88)
        layer?.backgroundColor = isSelectedItem ? Palette.primaryContainer.withAlphaComponent(0.15).cgColor : NSColor.clear.cgColor
        iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: displayTitle)
        iconView.contentTintColor = color
        titleField.stringValue = displayTitle
        titleField.textColor = color
    }
}
