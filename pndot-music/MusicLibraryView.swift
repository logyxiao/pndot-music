import Cocoa

final class MusicLibraryView: NSView {
    private enum Page: Int {
        case library
        case playlists
        case settings
    }

    private let sidebarWidth: CGFloat = 214
    private let playerHeight: CGFloat = 92
    private let mainArea = NSView()
    private let sidebar = NSVisualEffectView()
    private let scrollView = NSScrollView()
    private let libraryStore = MusicLibraryStore.shared
    private var navButtons: [Page: SidebarNavButton] = [:]
    private var currentPage: Page = .library
    private var topBar: NSView?
    private var playerBar: NSView?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        buildLayout()
        show(page: .library)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyThemeAppearance()
    }

    private func buildLayout() {
        let player = makePlayerBar()
        playerBar = player
        [sidebar, mainArea, player].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }

        configureSidebar()

        let topBar = makeTopBar()
        self.topBar = topBar
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        [topBar, scrollView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            mainArea.addSubview($0)
        }

        NSLayoutConstraint.activate([
            sidebar.leadingAnchor.constraint(equalTo: leadingAnchor),
            sidebar.topAnchor.constraint(equalTo: topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: player.topAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: sidebarWidth),

            mainArea.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            mainArea.trailingAnchor.constraint(equalTo: trailingAnchor),
            mainArea.topAnchor.constraint(equalTo: topAnchor),
            mainArea.bottomAnchor.constraint(equalTo: player.topAnchor),

            topBar.leadingAnchor.constraint(equalTo: mainArea.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: mainArea.trailingAnchor),
            topBar.topAnchor.constraint(equalTo: mainArea.topAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 58),

            scrollView.leadingAnchor.constraint(equalTo: mainArea.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: mainArea.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            scrollView.bottomAnchor.constraint(equalTo: mainArea.bottomAnchor),

            player.leadingAnchor.constraint(equalTo: leadingAnchor),
            player.trailingAnchor.constraint(equalTo: trailingAnchor),
            player.bottomAnchor.constraint(equalTo: bottomAnchor),
            player.heightAnchor.constraint(equalToConstant: playerHeight)
        ])
    }

    private func configureSidebar() {
        sidebar.subviews.forEach { $0.removeFromSuperview() }
        sidebar.material = .sidebar
        sidebar.blendingMode = .withinWindow
        sidebar.state = .active

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 38, left: 18, bottom: 20, right: 18)
        stack.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(stack)

        let brand = NSStackView()
        brand.orientation = .horizontal
        brand.alignment = .centerY
        brand.spacing = 10

        let logo = NSImageView(image: NSImage(named: "Logo") ?? NSImage())
        logo.imageScaling = .scaleProportionallyUpOrDown
        logo.translatesAutoresizingMaskIntoConstraints = false
        logo.widthAnchor.constraint(equalToConstant: 34).isActive = true
        logo.heightAnchor.constraint(equalToConstant: 34).isActive = true

        brand.addArrangedSubview(logo)
        brand.addArrangedSubview(label("pndot", size: 24, weight: .bold, color: Palette.primary))
        stack.addArrangedSubview(brand)
        stack.addArrangedSubview(sectionLabel(t("library.section")))

        navButtons.removeAll()
        let library = navButton("rectangle.stack.fill", t("nav.library"), page: .library)
        let playlists = navButton("music.note.list", t("nav.playlists"), page: .playlists)
        let settings = navButton("gearshape", t("nav.settings"), page: .settings)
        [library, playlists, settings].forEach { stack.addArrangedSubview($0) }
        stack.addArrangedSubview(NSView())

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            stack.topAnchor.constraint(equalTo: sidebar.topAnchor),
            stack.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor)
        ])
    }

    @objc private func navButtonPressed(_ sender: NSButton) {
        guard let page = Page(rawValue: sender.tag) else { return }
        show(page: page)
    }

    private func show(page: Page) {
        currentPage = page
        updateNavSelection()
        layer?.backgroundColor = Palette.background.cgColor

        let content: NSView
        switch page {
        case .library:
            content = makeLibraryContent()
        case .playlists:
            content = makePlaylistContent()
        case .settings:
            content = makeSettingsContent()
        }

        content.translatesAutoresizingMaskIntoConstraints = false
        let wrapper = FlippedDocumentView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(content)
        scrollView.documentView = wrapper

        NSLayoutConstraint.activate([
            wrapper.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            wrapper.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.contentView.heightAnchor),
            content.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            content.topAnchor.constraint(equalTo: wrapper.topAnchor),
            content.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor)
        ])
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: 0))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func rebuildInterface() {
        applyThemeAppearance()
        subviews.forEach { $0.removeFromSuperview() }
        removeConstraints(constraints)
        mainArea.subviews.forEach { $0.removeFromSuperview() }
        mainArea.removeConstraints(mainArea.constraints)
        sidebar.subviews.forEach { $0.removeFromSuperview() }
        sidebar.removeConstraints(sidebar.constraints)
        scrollView.documentView = nil
        navButtons.removeAll()
        topBar = nil
        playerBar = nil
        buildLayout()
        show(page: currentPage)
    }

    private func applyThemeAppearance() {
        switch AppPreferences.shared.theme {
        case .system:
            window?.appearance = nil
        case .light:
            window?.appearance = NSAppearance(named: .aqua)
        case .dark:
            window?.appearance = NSAppearance(named: .darkAqua)
        }
        layer?.backgroundColor = Palette.background.cgColor
    }

    @objc private func languagePressed(_ sender: NSButton) {
        AppPreferences.shared.language = sender.tag == 0 ? .chinese : .english
        NotificationCenter.default.post(name: .preferencesDidChange, object: nil)
        rebuildInterface()
    }

    @objc private func themePressed(_ sender: NSButton) {
        switch sender.tag {
        case 0:
            AppPreferences.shared.theme = .system
        case 2:
            AppPreferences.shared.theme = .dark
        default:
            AppPreferences.shared.theme = .light
        }
        NotificationCenter.default.post(name: .preferencesDidChange, object: nil)
        rebuildInterface()
    }

    @objc private func chooseMusicFolderPressed(_ sender: NSButton) {
        let panel = NSOpenPanel()
        panel.title = t("library.chooseFolder")
        panel.prompt = t("library.chooseFolder")
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard response == .OK, let folderURL = panel.url else { return }
            self?.libraryStore.addFolder(folderURL) { [weak self] _ in
                self?.show(page: .library)
            }
        }
    }

    @objc private func importMusicPressed(_ sender: NSButton) {
        let panel = NSOpenPanel()
        panel.title = t("library.importMusic")
        panel.prompt = t("library.importMusic")
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedFileTypes = ["mp3", "m4a", "aac", "wav", "aiff", "flac"]
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            _ = self?.libraryStore.importFiles(panel.urls)
            self?.show(page: .library)
        }
    }

    private func updateNavSelection() {
        for (page, button) in navButtons {
            button.isSelectedPage = page == currentPage
        }
    }

    private func makeTopBar() -> NSView {
        let bar = NSVisualEffectView()
        bar.material = .headerView
        bar.blendingMode = .withinWindow
        bar.state = .active

        let search = StyledSearchField(placeholder: t("search.placeholder"))

        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.spacing = 8
        actions.translatesAutoresizingMaskIntoConstraints = false
        actions.addArrangedSubview(SymbolButton(symbol: "hifispeaker.2", pointSize: 17))
        actions.addArrangedSubview(SymbolButton(symbol: "airplayaudio", pointSize: 17))
        actions.addArrangedSubview(SymbolButton(symbol: "ellipsis", pointSize: 17))

        [search, actions].forEach { bar.addSubview($0) }
        NSLayoutConstraint.activate([
            search.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 30),
            search.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            search.widthAnchor.constraint(equalToConstant: 250),

            actions.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -24),
            actions.centerYAnchor.constraint(equalTo: search.centerYAnchor)
        ])

        return bar
    }

    private func makeLibraryContent() -> NSView {
        if libraryStore.tracks.isEmpty {
            return centeredPage(libraryEmptyState())
        }
        return libraryImportedContent()
    }

    private func libraryEmptyState() -> NSView {
        EmptyStateView(
            icon: "music.note.house",
            title: t("library.empty.title"),
            subtitle: t("library.empty.subtitle"),
            actions: [
                ActionButton(title: t("library.chooseFolder"), symbol: "folder", selected: true, target: self, action: #selector(chooseMusicFolderPressed(_:)), minWidth: 158),
                ActionButton(title: t("library.importMusic"), symbol: "square.and.arrow.down", selected: false, target: self, action: #selector(importMusicPressed(_:)), minWidth: 132)
            ]
        )
    }

    private func libraryImportedContent() -> NSView {
        let stack = pageStack()
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 26, left: 32, bottom: 36, right: 32)
        stack.addArrangedSubview(libraryHeader())
        stack.addArrangedSubview(libraryTrackList())
        stack.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return stack
    }

    private func libraryHeader() -> NSView {
        let header = NSStackView()
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 16
        header.translatesAutoresizingMaskIntoConstraints = false

        let text = NSStackView()
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 4
        text.addArrangedSubview(label(t("library.importedTitle"), size: 25, weight: .bold, color: Palette.text))
        text.addArrangedSubview(label(String(format: t("library.importedSubtitle"), libraryStore.tracks.count), size: 12, weight: .regular, color: Palette.secondaryText))

        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.alignment = .centerY
        actions.spacing = 10
        actions.addArrangedSubview(ActionButton(title: t("library.scanFolder"), symbol: "folder.badge.plus", selected: false, target: self, action: #selector(chooseMusicFolderPressed(_:)), minWidth: 128))
        actions.addArrangedSubview(ActionButton(title: t("library.addMore"), symbol: "square.and.arrow.down", selected: true, target: self, action: #selector(importMusicPressed(_:)), minWidth: 118))

        header.addArrangedSubview(text)
        header.addArrangedSubview(NSView())
        header.addArrangedSubview(actions)

        return header
    }

    private func libraryTrackList() -> NSView {
        let list = RoundedView(fillColor: Palette.panel, cornerRadius: 10)
        list.layer?.borderWidth = 1
        list.layer?.borderColor = Palette.outline.withAlphaComponent(0.22).cgColor
        list.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .width
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        list.addSubview(stack)

        stack.addArrangedSubview(libraryListHeader())
        let visibleTracks = Array(libraryStore.tracks.prefix(80))
        for track in visibleTracks {
            stack.addArrangedSubview(libraryTrackRow(track))
        }

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: list.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: list.trailingAnchor),
            stack.topAnchor.constraint(equalTo: list.topAnchor),
            stack.bottomAnchor.constraint(equalTo: list.bottomAnchor)
        ])

        return list
    }

    private func libraryListHeader() -> NSView {
        libraryRow(
            title: t("library.trackName"),
            subtitle: t("library.source"),
            trailing: t("library.kind"),
            titleWeight: .semibold,
            color: Palette.secondaryText
        )
    }

    private func libraryTrackRow(_ track: MusicTrack) -> NSView {
        libraryRow(
            title: track.title,
            subtitle: track.source,
            trailing: track.fileExtension,
            titleWeight: .medium,
            color: Palette.text
        )
    }

    private func libraryRow(title: String, subtitle: String, trailing: String, titleWeight: NSFont.Weight, color: NSColor) -> NSView {
        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = label(title, size: 12, weight: titleWeight, color: color)
        titleLabel.maximumNumberOfLines = 1

        let subtitleLabel = label(subtitle, size: 11, weight: .regular, color: Palette.secondaryText)
        subtitleLabel.maximumNumberOfLines = 1

        let trailingLabel = label(trailing, size: 11, weight: .medium, color: Palette.secondaryText)
        trailingLabel.alignment = .right

        [titleLabel, subtitleLabel, trailingLabel].forEach { row.addSubview($0) }
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 42),

            titleLabel.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: subtitleLabel.leadingAnchor, constant: -18),
            titleLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),

            subtitleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingLabel.leadingAnchor, constant: -18),
            subtitleLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 140),

            trailingLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            trailingLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            trailingLabel.widthAnchor.constraint(equalToConstant: 56)
        ])
        return row
    }

    private func makePlaylistContent() -> NSView {
        centeredPage(EmptyStateView(
            icon: "music.note.list",
            title: t("playlists.empty.title"),
            subtitle: t("playlists.empty.subtitle")
        ))
    }

    private func makeSettingsContent() -> NSView {
        let stack = pageStack()
        stack.spacing = 22
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 32, bottom: 32, right: 32)
        stack.addArrangedSubview(settingsAppearancePanel())
        return stack
    }

    private func settingsAppearancePanel() -> NSView {
        let section = NSStackView()
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 0
        section.translatesAutoresizingMaskIntoConstraints = false

        let header = NSStackView()
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 8
        header.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 8, right: 0)

        let icon = RoundedView(fillColor: Palette.primaryContainer.withAlphaComponent(0.16), cornerRadius: 6)
        icon.translatesAutoresizingMaskIntoConstraints = false
        let iconImage = NSImageView(image: NSImage(systemSymbolName: "paintpalette", accessibilityDescription: nil) ?? NSImage())
        iconImage.contentTintColor = Palette.primary
        iconImage.translatesAutoresizingMaskIntoConstraints = false
        icon.addSubview(iconImage)

        let headerText = NSStackView()
        headerText.orientation = .vertical
        headerText.alignment = .leading
        headerText.spacing = 2
        headerText.addArrangedSubview(label(t("appearance.title"), size: 13, weight: .semibold, color: Palette.text))

        header.addArrangedSubview(icon)
        header.addArrangedSubview(headerText)
        section.addArrangedSubview(header)
        section.addArrangedSubview(settingsControlRow(
            symbol: "circle.lefthalf.filled",
            title: t("theme.title"),
            subtitle: t("theme.subtitle"),
            control: settingsSegmentedControl(
                options: [
                    ("desktopcomputer", t("theme.system"), 0, AppPreferences.shared.theme == .system),
                    ("sun.max", t("theme.light.short"), 1, AppPreferences.shared.theme == .light),
                    ("moon", t("theme.dark.short"), 2, AppPreferences.shared.theme == .dark)
                ],
                action: #selector(themePressed(_:)),
                height: 34,
                optionWidth: 80
            )
        ))
        section.addArrangedSubview(settingsInsetSeparator())
        section.addArrangedSubview(settingsControlRow(
            symbol: "globe",
            title: t("language.title"),
            subtitle: t("language.subtitle"),
            control: settingsSegmentedControl(
                options: [
                    ("doc.text", t("language.zh.full"), 0, AppPreferences.shared.language == .chinese),
                    ("globe", t("language.en"), 1, AppPreferences.shared.language == .english)
                ],
                action: #selector(languagePressed(_:)),
                height: 34,
                optionWidth: 104
            )
        ))

        NSLayoutConstraint.activate([
            section.widthAnchor.constraint(greaterThanOrEqualToConstant: 520),
            section.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),
            iconImage.widthAnchor.constraint(equalToConstant: 13),
            iconImage.heightAnchor.constraint(equalToConstant: 13),
            iconImage.centerXAnchor.constraint(equalTo: icon.centerXAnchor),
            iconImage.centerYAnchor.constraint(equalTo: icon.centerYAnchor)
        ])
        return section
    }

    private func settingsControlRow(symbol: String, title: String, subtitle: String, control: NSView) -> NSView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        row.edgeInsets = NSEdgeInsets(top: 10, left: 32, bottom: 10, right: 0)
        row.translatesAutoresizingMaskIntoConstraints = false

        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = Palette.secondaryText
        icon.translatesAutoresizingMaskIntoConstraints = false

        let text = NSStackView()
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 2
        text.addArrangedSubview(label(title, size: 13, weight: .semibold, color: Palette.text))
        let subtitleLabel = label(subtitle, size: 10, weight: .regular, color: Palette.secondaryText)
        subtitleLabel.maximumNumberOfLines = 2
        text.addArrangedSubview(subtitleLabel)

        row.addArrangedSubview(icon)
        row.addArrangedSubview(text)
        row.addArrangedSubview(NSView())
        row.addArrangedSubview(control)

        NSLayoutConstraint.activate([
            row.widthAnchor.constraint(greaterThanOrEqualToConstant: 488),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16)
        ])
        return row
    }

    private func settingsInsetSeparator() -> NSView {
        let wrapper = NSStackView()
        wrapper.orientation = .horizontal
        wrapper.alignment = .centerY
        wrapper.edgeInsets = NSEdgeInsets(top: 0, left: 32, bottom: 0, right: 0)
        wrapper.translatesAutoresizingMaskIntoConstraints = false

        let separator = RoundedView(fillColor: Palette.outline.withAlphaComponent(0.18), cornerRadius: 0.5)
        separator.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addArrangedSubview(separator)

        NSLayoutConstraint.activate([
            wrapper.widthAnchor.constraint(greaterThanOrEqualToConstant: 488),
            separator.widthAnchor.constraint(greaterThanOrEqualToConstant: 456),
            separator.heightAnchor.constraint(equalToConstant: 1)
        ])
        return wrapper
    }

    private func settingsSegmentedControl(options: [(symbol: String, title: String, tag: Int, selected: Bool)], action: Selector, height: CGFloat, optionWidth: CGFloat) -> NSView {
        let control = RoundedView(fillColor: Palette.surface.withAlphaComponent(Palette.isDark ? 0.68 : 0.72), cornerRadius: height / 2)
        control.layer?.borderWidth = 1
        control.layer?.borderColor = Palette.outline.withAlphaComponent(0.38).cgColor
        control.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        stack.translatesAutoresizingMaskIntoConstraints = false
        control.addSubview(stack)

        options.forEach { option in
            stack.addArrangedSubview(settingsSegmentedOption(
                symbol: option.symbol,
                title: option.title,
                tag: option.tag,
                selected: option.selected,
                action: action,
                height: height - 8,
                width: optionWidth
            ))
        }

        NSLayoutConstraint.activate([
            control.heightAnchor.constraint(equalToConstant: height),
            control.widthAnchor.constraint(equalToConstant: CGFloat(options.count) * optionWidth + CGFloat(max(options.count - 1, 0)) * 2 + 8),
            stack.leadingAnchor.constraint(equalTo: control.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            stack.topAnchor.constraint(equalTo: control.topAnchor),
            stack.bottomAnchor.constraint(equalTo: control.bottomAnchor)
        ])
        return control
    }

    private func settingsSegmentedOption(symbol: String, title: String, tag: Int, selected: Bool, action: Selector, height: CGFloat, width: CGFloat) -> NSButton {
        let button = PointingButton()
        button.title = ""
        button.tag = tag
        button.target = self
        button.action = action
        button.isBordered = false
        button.bezelStyle = .regularSquare
        button.wantsLayer = true
        button.layer?.cornerRadius = height / 2
        button.layer?.backgroundColor = (selected ? (Palette.isDark ? Palette.surfaceHigh : NSColor.white.withAlphaComponent(0.9)) : NSColor.clear).cgColor
        button.translatesAutoresizingMaskIntoConstraints = false

        let inner = NonInteractiveStackView()
        inner.orientation = .horizontal
        inner.alignment = .centerY
        inner.spacing = 5
        inner.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(inner)

        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: title) ?? NSImage())
        icon.contentTintColor = selected ? Palette.primary : Palette.secondaryText
        icon.translatesAutoresizingMaskIntoConstraints = false
        inner.addArrangedSubview(icon)
        inner.addArrangedSubview(label(title, size: 11, weight: .semibold, color: selected ? Palette.primary : Palette.secondaryText))

        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: width),
            button.heightAnchor.constraint(equalToConstant: height),
            icon.widthAnchor.constraint(equalToConstant: 13),
            icon.heightAnchor.constraint(equalToConstant: 13),
            inner.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            inner.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            inner.leadingAnchor.constraint(greaterThanOrEqualTo: button.leadingAnchor, constant: 8),
            inner.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -8)
        ])
        return button
    }

    private func makePlayerBar() -> NSView {
        let bar = NSVisualEffectView()
        bar.material = .hudWindow
        bar.blendingMode = .withinWindow
        bar.state = .active

        let nowPlaying = NSStackView()
        nowPlaying.orientation = .horizontal
        nowPlaying.alignment = .centerY
        nowPlaying.spacing = 12
        nowPlaying.translatesAutoresizingMaskIntoConstraints = false

        let cover = RoundedView(fillColor: Palette.surfaceHigh.withAlphaComponent(Palette.isDark ? 0.58 : 0.72), cornerRadius: 12)
        cover.layer?.borderWidth = 1
        cover.layer?.borderColor = Palette.outline.withAlphaComponent(0.2).cgColor
        cover.translatesAutoresizingMaskIntoConstraints = false

        let coverIcon = NSImageView(image: NSImage(systemSymbolName: "music.note", accessibilityDescription: nil) ?? NSImage())
        coverIcon.contentTintColor = Palette.secondaryText.withAlphaComponent(0.44)
        coverIcon.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(coverIcon)

        let info = NSStackView()
        info.orientation = .vertical
        info.spacing = 2
        info.addArrangedSubview(label(t("player.empty.title"), size: 13, weight: .semibold, color: Palette.text.withAlphaComponent(0.72)))
        info.addArrangedSubview(label(t("player.empty.subtitle"), size: 11, weight: .regular, color: Palette.secondaryText.withAlphaComponent(0.68)))

        nowPlaying.addArrangedSubview(cover)
        nowPlaying.addArrangedSubview(info)
        nowPlaying.addArrangedSubview(DisabledSymbolButton(symbol: "heart"))

        let controls = NSStackView()
        controls.orientation = .vertical
        controls.alignment = .centerX
        controls.spacing = 9
        controls.translatesAutoresizingMaskIntoConstraints = false

        let buttons = NSStackView()
        buttons.orientation = .horizontal
        buttons.alignment = .centerY
        buttons.spacing = 16
        buttons.addArrangedSubview(DisabledSymbolButton(symbol: "shuffle"))
        buttons.addArrangedSubview(DisabledSymbolButton(symbol: "backward.fill", tint: Palette.text))
        buttons.addArrangedSubview(DisabledSymbolButton(symbol: "play.fill", tint: Palette.text, filled: true))
        buttons.addArrangedSubview(DisabledSymbolButton(symbol: "forward.fill", tint: Palette.text))
        buttons.addArrangedSubview(DisabledSymbolButton(symbol: "repeat"))

        controls.addArrangedSubview(buttons)
        controls.addArrangedSubview(progressLine(width: 330, fill: 0, color: Palette.secondaryText.withAlphaComponent(0.38)))

        let extras = NSStackView()
        extras.orientation = .horizontal
        extras.alignment = .centerY
        extras.spacing = 10
        extras.translatesAutoresizingMaskIntoConstraints = false
        extras.addArrangedSubview(DisabledSymbolButton(symbol: "speaker.wave.2"))
        extras.addArrangedSubview(progressLine(width: 82, fill: 0, color: Palette.secondaryText.withAlphaComponent(0.38)))
        extras.addArrangedSubview(DisabledSymbolButton(symbol: "music.note"))
        extras.addArrangedSubview(DisabledSymbolButton(symbol: "list.bullet"))
        extras.addArrangedSubview(DisabledSymbolButton(symbol: "hifispeaker.2"))

        [nowPlaying, controls, extras].forEach { bar.addSubview($0) }
        NSLayoutConstraint.activate([
            cover.widthAnchor.constraint(equalToConstant: 54),
            cover.heightAnchor.constraint(equalToConstant: 54),
            coverIcon.widthAnchor.constraint(equalToConstant: 22),
            coverIcon.heightAnchor.constraint(equalToConstant: 22),
            coverIcon.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            coverIcon.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
            nowPlaying.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 28),
            nowPlaying.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            nowPlaying.widthAnchor.constraint(equalToConstant: 250),
            controls.centerXAnchor.constraint(equalTo: bar.centerXAnchor),
            controls.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            extras.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -28),
            extras.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            extras.widthAnchor.constraint(greaterThanOrEqualToConstant: 230)
        ])
        return bar
    }

    private func navButton(_ symbol: String, _ title: String, page: Page) -> SidebarNavButton {
        let button = SidebarNavButton(symbol: symbol, title: title, tag: page.rawValue, target: self, action: #selector(navButtonPressed(_:)))
        navButtons[page] = button
        return button
    }

    private func pageStack() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 24
        stack.edgeInsets = NSEdgeInsets(top: 28, left: 36, bottom: 32, right: 36)
        return stack
    }

    private func centeredPage(_ content: NSView) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        content.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(content)

        NSLayoutConstraint.activate([
            content.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            content.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -10),
            content.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 36),
            content.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -36),
            content.topAnchor.constraint(greaterThanOrEqualTo: container.topAnchor, constant: 28),
            content.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -32)
        ])

        return container
    }

    private func progressLine(width: CGFloat, fill: CGFloat, color: NSColor) -> NSView {
        let track = RoundedView(fillColor: NSColor.black.withAlphaComponent(0.1), cornerRadius: 2)
        track.translatesAutoresizingMaskIntoConstraints = false
        track.widthAnchor.constraint(equalToConstant: width).isActive = true
        track.heightAnchor.constraint(equalToConstant: 4).isActive = true

        let filled = RoundedView(fillColor: color, cornerRadius: 2)
        filled.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(filled)
        NSLayoutConstraint.activate([
            filled.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            filled.topAnchor.constraint(equalTo: track.topAnchor),
            filled.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            filled.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: fill)
        ])
        return track
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        label(text.uppercased(), size: 11, weight: .medium, color: Palette.secondaryText.withAlphaComponent(0.7))
    }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.lineBreakMode = .byTruncatingTail
        field.maximumNumberOfLines = 1
        field.translatesAutoresizingMaskIntoConstraints = false
        return field
    }

    private func t(_ key: String) -> String {
        L10n.text(key)
    }
}

extension Notification.Name {
    static let preferencesDidChange = Notification.Name("pndotMusicPreferencesDidChange")
}
