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
    init(symbol: String, pointSize: CGFloat = 18, tint: NSColor = Palette.secondaryText, filled: Bool = false, toolTip: String? = nil, target: AnyObject? = nil, action: Selector? = nil) {
        super.init(frame: .zero)
        title = ""
        self.toolTip = toolTip
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        imagePosition = .imageOnly
        isBordered = false
        self.target = target
        self.action = action
        contentTintColor = tint
        wantsLayer = true
        layer?.cornerRadius = filled ? 22 : 10
        layer?.backgroundColor = filled ? Palette.primary.cgColor : NSColor.clear.cgColor
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: filled ? 44 : 36).isActive = true
        heightAnchor.constraint(equalToConstant: filled ? 44 : 36).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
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
