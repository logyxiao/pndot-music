import Cocoa

final class StyledSearchField: NSView, NSTextFieldDelegate {
    private var isFieldFocused = false
    private let iconView = NSImageView()
    private let textField = NSTextField()
    private let clearButton = PointingButton()
    private let placeholder: String

    init(placeholder: String) {
        self.placeholder = placeholder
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
        clearButton.translatesAutoresizingMaskIntoConstraints = false
        clearButton.isHidden = true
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
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    @objc private func clearSearch() {
        textField.stringValue = ""
        clearButton.isHidden = true
        window?.makeFirstResponder(textField)
    }

    private func updateAppearance() {
        let accent = NSColor.keyboardFocusIndicatorColor
        let idleBackground = Palette.isDark ? NSColor.white.withAlphaComponent(0.08) : NSColor.white.withAlphaComponent(0.58)
        let focusedBackground = Palette.isDark ? NSColor.white.withAlphaComponent(0.13) : NSColor.white.withAlphaComponent(0.9)
        let idleBorder = Palette.isDark ? NSColor.white.withAlphaComponent(0.1) : NSColor.black.withAlphaComponent(0.08)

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
        layer?.borderWidth = isFieldFocused ? 1.5 : 1
        layer?.borderColor = (isFieldFocused ? accent.withAlphaComponent(0.82) : idleBorder).cgColor
        layer?.shadowColor = isFieldFocused ? accent.withAlphaComponent(0.2).cgColor : NSColor.clear.cgColor
        layer?.shadowOpacity = isFieldFocused ? 1 : 0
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
