import Cocoa
import QuartzCore

final class MusicLibraryView: NSView {
    override var acceptsFirstResponder: Bool { true }

    private enum Page: Int {
        case library
        case playlists
        case settings
        case nowPlaying
    }

    private enum DetailSelection {
        case libraryFolder(String)
        case playlist(String)
    }

    private let sidebarWidth: CGFloat = 214
    private let playerHeight: CGFloat = 92
    private let mainArea = NSView()
    private let sidebar = NSView()
    private let scrollView = NSScrollView()
    private let libraryStore = MusicLibraryStore.shared
    private let audioPlayer = AudioPlayerController.shared
    private let lyricsStore = LyricsStore.shared
    private let lyricsOffsetKey = "player.lyrics.timeOffset"
    private var navButtons: [Page: SidebarNavButton] = [:]
    private var currentPage: Page = .library
    private var previousContentPage: Page = .library
    private var previousDetailSelection: DetailSelection?
    private var detailSelection: DetailSelection?
    private var isLibraryExpanded = true
    private var isPlaylistsExpanded = true
    private var searchQuery = ""
    private var topBar: NSView?
    private var playerBar: NSView?
    private var playerBarConstraints: [NSLayoutConstraint] = []
    private var progressTimer: Timer?
    private var playlistSelectionPopover: NSPopover?
    private var playlistSelectionTrackID: String?
    private var lastRenderedLyricsKey: String?
    private var lastProgressInteractionTime: TimeInterval = 0
    private var lastPlayerBarRenderTime: TimeInterval = 0
    private weak var activeLyricsLineView: KaraokeLyricLineView?
    private weak var lyricsScrollView: NSScrollView?
    private weak var lyricsDocumentView: NSView?
    private var lyricLineViews: [KaraokeLyricLineView] = []
    private var renderedLyricsActiveIndex: Int?
    private var activeLyricsText = ""
    private var activeLyricsStartTime: TimeInterval = 0
    private var activeLyricsEndTime: TimeInterval = 0
    private var lyricsTimeOffset: TimeInterval {
        get { UserDefaults.standard.double(forKey: lyricsOffsetKey) }
        set { UserDefaults.standard.set(max(-8, min(8, newValue)), forKey: lyricsOffsetKey) }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        NotificationCenter.default.addObserver(self, selector: #selector(audioPlaybackChanged(_:)), name: .audioPlaybackDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(favoritesChanged(_:)), name: .libraryFavoritesDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(favoritesChanged(_:)), name: .libraryPlaylistsDidChange, object: nil)
        audioPlayer.restorePlaybackState(from: libraryStore.tracks)
        wantsLayer = true
        buildLayout()
        show(page: .library)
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
        scrollView.hasHorizontalScroller = false
        scrollView.horizontalScrollElasticity = .none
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
        playerBarConstraints = constraints.filter {
            ($0.firstItem as AnyObject?) === player || ($0.secondItem as AnyObject?) === player
        }
    }

    private func configureSidebar() {
        sidebar.subviews.forEach { $0.removeFromSuperview() }
        sidebar.wantsLayer = true
        sidebar.layer?.backgroundColor = Palette.background.cgColor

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

        navButtons.removeAll()
        let library = navButton(isLibraryExpanded ? "chevron.down" : "chevron.right", t("nav.library"), page: .library)
        let playlists = navButton(isPlaylistsExpanded ? "chevron.down" : "chevron.right", t("nav.playlists"), page: .playlists)
        let settings = navButton("gearshape", t("nav.settings"), page: .settings)
        stack.addArrangedSubview(library)
        if isLibraryExpanded {
            libraryStore.folderSummaries.prefix(6).enumerated().forEach { index, folder in
                stack.addArrangedSubview(sidebarTreeButton(
                    symbol: "folder",
                    title: folder.name,
                    tag: index,
                    selected: isSelectedLibraryFolder(folder.id),
                    action: #selector(libraryFolderPressed(_:))
                ))
            }
        }
        stack.addArrangedSubview(playlists)
        if isPlaylistsExpanded {
            displayPlaylists.prefix(6).enumerated().forEach { index, playlist in
                stack.addArrangedSubview(sidebarTreeButton(
                    symbol: "music.note.list",
                    title: playlist.title,
                    tag: index,
                    selected: isSelectedPlaylist(playlist.id),
                    action: #selector(playlistPressed(_:))
                ))
            }
        }
        stack.addArrangedSubview(settings)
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
        if page == .library {
            isLibraryExpanded.toggle()
            detailSelection = nil
            configureSidebar()
        } else if page == .playlists {
            isPlaylistsExpanded.toggle()
            detailSelection = nil
            configureSidebar()
        } else {
            detailSelection = nil
        }
        show(page: page)
    }

    @objc private func libraryFolderPressed(_ sender: NSButton) {
        let folders = libraryStore.folderSummaries
        guard folders.indices.contains(sender.tag) else { return }
        currentPage = .library
        detailSelection = .libraryFolder(folders[sender.tag].id)
        configureSidebar()
        updateNavSelection()
        show(page: .library)
    }

    @objc private func playlistPressed(_ sender: NSButton) {
        let playlists = displayPlaylists
        guard playlists.indices.contains(sender.tag) else { return }
        currentPage = .playlists
        detailSelection = .playlist(playlists[sender.tag].id)
        configureSidebar()
        updateNavSelection()
        show(page: .playlists)
    }

    private func show(page: Page) {
        if page == .nowPlaying, currentPage != .nowPlaying {
            previousContentPage = currentPage
            previousDetailSelection = detailSelection
        }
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
        case .nowPlaying:
            content = makeNowPlayingPageContent()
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
        playerBarConstraints.removeAll()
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
                self?.configureSidebar()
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
        panel.allowedFileTypes = ["mp3", "m4a", "aac", "wav", "aiff", "aif", "flac", "ogg", "opus"]
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            _ = self?.libraryStore.importFiles(panel.urls)
            self?.configureSidebar()
            self?.show(page: .library)
        }
    }

    @objc private func playPausePressed(_ sender: NSButton) {
        audioPlayer.togglePlayPause()
    }

    @objc private func previousPressed(_ sender: NSButton) {
        audioPlayer.playPrevious()
    }

    @objc private func nextPressed(_ sender: NSButton) {
        audioPlayer.playNext()
    }

    @objc private func shufflePressed(_ sender: NSButton) {
        audioPlayer.toggleShuffle()
    }

    @objc private func repeatPressed(_ sender: NSButton) {
        audioPlayer.cycleRepeatMode()
    }

    @objc private func lyricsEarlierPressed(_ sender: NSButton) {
        updateLyricsOffset(by: 0.5)
    }

    @objc private func lyricsLaterPressed(_ sender: NSButton) {
        updateLyricsOffset(by: -0.5)
    }

    @objc private func lyricsResetTimingPressed(_ sender: NSButton) {
        lyricsTimeOffset = 0
        refreshLyricsPage(force: true, rebuildBar: true)
    }

    @objc private func progressChanged(_ sender: PlayerSlider) {
        lastProgressInteractionTime = ProcessInfo.processInfo.systemUptime
        audioPlayer.seek(toProgress: sender.value)
    }

    @objc private func volumeChanged(_ sender: PlayerSlider) {
        audioPlayer.setVolume(Float(sender.value))
    }

    @objc private func volumePressed(_ sender: NSButton) {
        audioPlayer.toggleMute()
    }

    @objc private func queuePressed(_ sender: NSButton) {
        detailSelection = previousDetailSelection
        show(page: previousContentPage)
    }

    @objc private func audioPlaybackChanged(_ notification: Notification) {
        if !isProgressInteractionRecent {
            rebuildPlayerBar()
        }
        refreshLyricsPage()
        updateActiveLyricsHighlight()
        updateProgressTimer()
    }

    @objc private func nowPlayingPressed(_ sender: NSButton) {
        guard audioPlayer.currentTrack != nil else { return }
        show(page: .nowPlaying)
    }

    @objc private func backFromNowPlayingPressed(_ sender: NSButton) {
        detailSelection = previousDetailSelection
        show(page: previousContentPage)
    }

    @objc private func toggleFavoritePressed(_ sender: NSButton) {
        guard let track = trackForPlaylistAction(sender) else { return }
        showAddToPlaylistMenu(for: track, from: sender)
    }

    @objc private func favoritesChanged(_ notification: Notification) {
        configureSidebar()
        rebuildPlayerBar()
        if playlistSelectionPopover?.isShown == true {
            return
        }
        if currentPage == .nowPlaying {
            show(page: .nowPlaying)
        } else if currentPage == .playlists {
            show(page: .playlists)
        }
    }

    @objc private func createPlaylistPressed(_ sender: NSButton) {
        presentCreatePlaylist(trackIDToAdd: nil)
    }

    private func searchQueryChanged(_ query: String) {
        searchQuery = query
        guard currentPage == .library || currentPage == .playlists else { return }
        show(page: currentPage)
    }

    @objc private func addTrackToPlaylistMenuItemPressed(_ sender: NSMenuItem) {
        guard let payload = sender.representedObject as? [String: String],
              let trackID = payload["trackID"],
              let playlistID = payload["playlistID"] else { return }
        libraryStore.addTrack(trackID, toPlaylist: playlistID)
        currentPage = .playlists
        detailSelection = .playlist(playlistID)
        isPlaylistsExpanded = true
        configureSidebar()
        show(page: .playlists)
    }

    @objc private func createPlaylistAndAddMenuItemPressed(_ sender: NSMenuItem) {
        presentCreatePlaylist(trackIDToAdd: sender.representedObject as? String)
    }

    @objc private func playlistSelectionCheckboxPressed(_ sender: NSButton) {
        guard let trackID = playlistSelectionTrackID,
              let playlistID = sender.identifier?.rawValue else { return }
        libraryStore.setTrack(trackID, inPlaylist: playlistID, included: sender.state == .on)
        sender.contentTintColor = sender.state == .on ? favoriteActiveTint : Palette.secondaryText
        rebuildPlayerBar()
        if currentPage == .playlists || currentPage == .nowPlaying {
            show(page: currentPage)
        }
    }

    @objc private func createPlaylistFromSelectionPressed(_ sender: NSButton) {
        let trackID = playlistSelectionTrackID
        playlistSelectionPopover?.close()
        playlistSelectionPopover = nil
        presentCreatePlaylist(trackIDToAdd: trackID)
    }

    private func trackForPlaylistAction(_ sender: NSButton) -> MusicTrack? {
        if let trackID = sender.identifier?.rawValue,
           let track = libraryStore.tracks.first(where: { $0.id == trackID }) {
            return track
        }
        return audioPlayer.currentTrack
    }

    private func showAddToPlaylistMenu(for track: MusicTrack, from sender: NSButton) {
        playlistSelectionTrackID = track.id
        playlistSelectionPopover?.close()

        let playlists = displayPlaylists
        let rowHeight: CGFloat = 28
        let height = min(CGFloat(playlists.count) * rowHeight + 78, 360)
        let content = RoundedView(fillColor: Palette.panel, cornerRadius: 12)
        content.frame = NSRect(x: 0, y: 0, width: 260, height: height)
        content.layer?.borderWidth = 1
        content.layer?.borderColor = Palette.outline.withAlphaComponent(0.18).cgColor

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)

        let titleLabel = label(t("playlists.addTo"), size: 12, weight: .semibold, color: Palette.text)
        stack.addArrangedSubview(titleLabel)

        for playlist in playlists {
            let checkbox = PointingButton(checkboxWithTitle: playlist.title, target: self, action: #selector(playlistSelectionCheckboxPressed(_:)))
            checkbox.identifier = NSUserInterfaceItemIdentifier(playlist.id)
            checkbox.state = libraryStore.playlist(playlist.id, contains: track.id) ? .on : .off
            checkbox.font = .systemFont(ofSize: 12, weight: .medium)
            checkbox.contentTintColor = checkbox.state == .on ? favoriteActiveTint : Palette.secondaryText
            checkbox.toolTip = playlist.title
            checkbox.lineBreakMode = .byTruncatingTail
            checkbox.translatesAutoresizingMaskIntoConstraints = false
            stack.addArrangedSubview(checkbox)
            NSLayoutConstraint.activate([
                checkbox.widthAnchor.constraint(equalToConstant: 228),
                checkbox.heightAnchor.constraint(equalToConstant: 24)
            ])
        }

        let createButton = ActionButton(title: t("playlists.newAndAdd"), symbol: "plus", selected: false, target: self, action: #selector(createPlaylistFromSelectionPressed(_:)), minWidth: 220)
        stack.addArrangedSubview(createButton)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor)
        ])

        let controller = NSViewController()
        controller.view = content
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = content.frame.size
        popover.contentViewController = controller
        playlistSelectionPopover = popover
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxY)
    }

    private func presentCreatePlaylist(trackIDToAdd: String?) {
        let alert = NSAlert()
        alert.messageText = t("playlists.create.title")
        alert.addButton(withTitle: t("common.create"))
        alert.addButton(withTitle: t("common.cancel"))

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 26))
        input.placeholderString = t("playlists.create.placeholder")
        alert.accessoryView = input

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let playlist = libraryStore.createPlaylist(title: input.stringValue)
        if let trackIDToAdd {
            libraryStore.addTrack(trackIDToAdd, toPlaylist: playlist.id)
        }
        currentPage = .playlists
        detailSelection = .playlist(playlist.id)
        isPlaylistsExpanded = true
        configureSidebar()
        show(page: .playlists)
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

        let search = StyledSearchField(placeholder: t("search.placeholder"), text: searchQuery) { [weak self] query in
            self?.searchQueryChanged(query)
        }

        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.spacing = 8
        actions.translatesAutoresizingMaskIntoConstraints = false
        actions.addArrangedSubview(SymbolButton(symbol: "hifispeaker.2", pointSize: 17, toolTip: t("topbar.device")))
        actions.addArrangedSubview(SymbolButton(symbol: "airplayaudio", pointSize: 17, toolTip: t("topbar.cast")))
        actions.addArrangedSubview(SymbolButton(symbol: "ellipsis", pointSize: 17, toolTip: t("topbar.more")))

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
        if case let .libraryFolder(folderID) = detailSelection {
            return libraryFolderContent(folderID: folderID)
        }
        if isSearching {
            return librarySearchContent()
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

    private func searchEmptyState() -> NSView {
        EmptyStateView(
            icon: "magnifyingglass",
            title: t("search.empty.title"),
            subtitle: String(format: t("search.empty.subtitle"), trimmedSearchQuery)
        )
    }

    private func libraryImportedContent() -> NSView {
        let stack = pageStack()
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 26, left: 32, bottom: 36, right: 32)
        stack.addArrangedSubview(libraryHeader())
        stack.addArrangedSubview(folderCardGrid())
        stack.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return stack
    }

    private func librarySearchContent() -> NSView {
        let tracks = filteredTracks(libraryStore.tracks)
        let stack = pageStack()
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 26, left: 32, bottom: 36, right: 32)
        stack.addArrangedSubview(collectionHeader(
            title: t("library.importedTitle"),
            subtitle: String(format: t("search.results"), tracks.count),
            actions: [
                ActionButton(title: t("library.scanFolder"), symbol: "folder.badge.plus", selected: false, target: self, action: #selector(chooseMusicFolderPressed(_:)), minWidth: 128),
                ActionButton(title: t("library.addMore"), symbol: "square.and.arrow.down", selected: true, target: self, action: #selector(importMusicPressed(_:)), minWidth: 118)
            ]
        ))
        stack.addArrangedSubview(tracks.isEmpty ? searchEmptyState() : libraryTrackList(tracks: tracks))
        return stack
    }

    private func libraryHeader() -> NSView {
        collectionHeader(
            title: t("library.importedTitle"),
            subtitle: String(format: t("library.importedSubtitle"), libraryStore.tracks.count),
            actions: [
                ActionButton(title: t("library.scanFolder"), symbol: "folder.badge.plus", selected: false, target: self, action: #selector(chooseMusicFolderPressed(_:)), minWidth: 128),
                ActionButton(title: t("library.addMore"), symbol: "square.and.arrow.down", selected: true, target: self, action: #selector(importMusicPressed(_:)), minWidth: 118)
            ]
        )
    }

    private func collectionHeader(title: String, subtitle: String, actions actionViews: [NSView]) -> NSView {
        let header = NSStackView()
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 16
        header.translatesAutoresizingMaskIntoConstraints = false

        let text = NSStackView()
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 4
        text.addArrangedSubview(label(title, size: 25, weight: .bold, color: Palette.text))
        text.addArrangedSubview(label(subtitle, size: 12, weight: .regular, color: Palette.secondaryText))

        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.alignment = .centerY
        actions.spacing = 10
        actionViews.forEach { actions.addArrangedSubview($0) }

        header.addArrangedSubview(text)
        header.addArrangedSubview(NSView())
        header.addArrangedSubview(actions)

        return header
    }

    private func libraryFolderContent(folderID: String) -> NSView {
        let stack = pageStack()
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 26, left: 32, bottom: 36, right: 32)
        let folder = libraryStore.folderSummaries.first { $0.id == folderID }
        let tracks = filteredTracks(libraryStore.tracks(inFolderWithID: folderID))
        stack.addArrangedSubview(collectionHeader(
            title: folder?.name ?? t("library.importedFiles"),
            subtitle: isSearching ? String(format: t("search.results"), tracks.count) : String(format: t("library.folderCount"), tracks.count),
            actions: [
                ActionButton(title: t("library.scanFolder"), symbol: "folder.badge.plus", selected: false, target: self, action: #selector(chooseMusicFolderPressed(_:)), minWidth: 128)
            ]
        ))
        stack.addArrangedSubview(tracks.isEmpty ? searchEmptyState() : libraryTrackList(tracks: tracks))
        return stack
    }

    private func folderCardGrid() -> NSView {
        let grid = NSGridView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.rowSpacing = 14
        grid.columnSpacing = 14
        grid.xPlacement = .leading
        grid.yPlacement = .top

        let cards = libraryStore.folderSummaries.enumerated().map { index, folder in
            collectionCard(
                symbol: "folder.fill",
                title: folder.name,
                subtitle: String(format: t("library.folderCount"), folder.trackCount),
                tag: index,
                action: #selector(libraryFolderPressed(_:))
            )
        }

        let columns = 3
        for start in stride(from: 0, to: cards.count, by: columns) {
            var row = Array(cards[start..<min(start + columns, cards.count)])
            while row.count < columns {
                row.append(NSView())
            }
            grid.addRow(with: row)
        }

        return grid
    }

    private func libraryTrackList(tracks: [MusicTrack]) -> NSView {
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
        let visibleTracks = Array(tracks.prefix(80))
        for track in visibleTracks {
            stack.addArrangedSubview(libraryTrackRow(track, queue: visibleTracks))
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

    private func libraryTrackRow(_ track: MusicTrack, queue: [MusicTrack]) -> NSView {
        let row = libraryRow(
            title: track.title,
            subtitle: track.source,
            trailing: track.fileExtension,
            titleWeight: .medium,
            color: Palette.text,
            accessory: playlistActionButton(for: track, pointSize: 14)
        )
        return DoubleClickTrackRow(content: row, track: track, queue: queue, target: self, action: #selector(trackDoubleClicked(_:)))
    }

    @objc private func trackDoubleClicked(_ sender: DoubleClickTrackRow) {
        audioPlayer.play(sender.track, in: sender.queue)
    }

    private func libraryRow(title: String, subtitle: String, trailing: String, titleWeight: NSFont.Weight, color: NSColor, accessory: NSView? = nil) -> NSView {
        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = label(title, size: 12, weight: titleWeight, color: color)
        titleLabel.maximumNumberOfLines = 1

        let subtitleLabel = label(subtitle, size: 11, weight: .regular, color: Palette.secondaryText)
        subtitleLabel.maximumNumberOfLines = 1

        let trailingLabel = label(trailing, size: 11, weight: .medium, color: Palette.secondaryText)
        trailingLabel.alignment = .right

        [titleLabel, subtitleLabel, trailingLabel].forEach { row.addSubview($0) }
        if let accessory {
            accessory.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(accessory)
        }

        var constraints: [NSLayoutConstraint] = [
            row.heightAnchor.constraint(equalToConstant: 42),

            titleLabel.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: subtitleLabel.leadingAnchor, constant: -18),
            titleLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),

            subtitleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            subtitleLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 140),

            trailingLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            trailingLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            trailingLabel.widthAnchor.constraint(equalToConstant: 56)
        ]
        if let accessory {
            constraints.append(contentsOf: [
                accessory.trailingAnchor.constraint(equalTo: trailingLabel.leadingAnchor, constant: -8),
                accessory.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: accessory.leadingAnchor, constant: -12)
            ])
        } else {
            constraints.append(subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingLabel.leadingAnchor, constant: -18))
        }
        NSLayoutConstraint.activate(constraints)
        return row
    }

    private func playlistActionButton(for track: MusicTrack, pointSize: CGFloat = 16) -> NSButton {
        let isFavorite = libraryStore.isFavorite(track.id)
        let button = SymbolButton(
            symbol: isFavorite ? "heart.fill" : "heart",
            pointSize: pointSize,
            tint: isFavorite ? favoriteActiveTint : Palette.secondaryText,
            toolTip: t("playlists.addTo"),
            target: self,
            action: #selector(toggleFavoritePressed(_:))
        )
        button.identifier = NSUserInterfaceItemIdentifier(track.id)
        return button
    }

    private func collectionCard(symbol: String, title: String, subtitle: String, tag: Int, action: Selector) -> NSView {
        let card = PointingButton()
        card.title = ""
        card.toolTip = title
        card.tag = tag
        card.target = self
        card.action = action
        card.isBordered = false
        card.bezelStyle = .regularSquare
        card.imagePosition = .noImage
        card.wantsLayer = true
        card.layer?.backgroundColor = Palette.panel.cgColor
        card.layer?.cornerRadius = 10
        card.layer?.borderWidth = 1
        card.layer?.borderColor = Palette.outline.withAlphaComponent(0.22).cgColor
        card.translatesAutoresizingMaskIntoConstraints = false

        let iconBox = RoundedView(fillColor: Palette.primaryContainer.withAlphaComponent(Palette.isDark ? 0.2 : 0.16), cornerRadius: 9)
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = Palette.primary
        icon.translatesAutoresizingMaskIntoConstraints = false
        iconBox.addSubview(icon)

        let titleLabel = label(title, size: 13, weight: .semibold, color: Palette.text)
        titleLabel.maximumNumberOfLines = 1

        let subtitleLabel = label(subtitle, size: 11, weight: .regular, color: Palette.secondaryText)
        subtitleLabel.maximumNumberOfLines = 1

        let content = NonInteractiveStackView()
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 0
        content.translatesAutoresizingMaskIntoConstraints = false
        content.addArrangedSubview(iconBox)
        content.setCustomSpacing(14, after: iconBox)
        content.addArrangedSubview(titleLabel)
        content.setCustomSpacing(4, after: titleLabel)
        content.addArrangedSubview(subtitleLabel)
        card.addSubview(content)

        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalToConstant: 164),
            card.heightAnchor.constraint(equalToConstant: 118),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(lessThanOrEqualTo: card.trailingAnchor, constant: -14),
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            iconBox.widthAnchor.constraint(equalToConstant: 36),
            iconBox.heightAnchor.constraint(equalToConstant: 36),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),
            icon.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            titleLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 136),
            subtitleLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 136)
        ])
        return card
    }

    private func makePlaylistContent() -> NSView {
        if case let .playlist(playlistID) = detailSelection {
            let playlist = displayPlaylists.first { $0.id == playlistID }
            let tracks = filteredTracks(libraryStore.tracks(inPlaylist: playlistID))
            let stack = pageStack()
            stack.spacing = 18
            stack.edgeInsets = NSEdgeInsets(top: 26, left: 32, bottom: 36, right: 32)
            stack.addArrangedSubview(collectionHeader(
                title: playlist?.title ?? t("playlists.title"),
                subtitle: isSearching ? String(format: t("search.results"), tracks.count) : String(format: t("playlists.count"), tracks.count),
                actions: [
                    ActionButton(title: t("playlists.create"), symbol: "plus", selected: true, target: self, action: #selector(createPlaylistPressed(_:)), minWidth: 116)
                ]
            ))
            stack.addArrangedSubview(tracks.isEmpty ? searchEmptyState() : libraryTrackList(tracks: tracks))
            return stack
        }
        if !displayPlaylists.isEmpty {
            return playlistsCardContent()
        }
        return centeredPage(EmptyStateView(
            icon: "music.note.list",
            title: t("playlists.empty.title"),
            subtitle: t("playlists.empty.subtitle"),
            actions: [
                ActionButton(title: t("playlists.create"), symbol: "plus", selected: true, target: self, action: #selector(createPlaylistPressed(_:)), minWidth: 116)
            ]
        ))
    }

    private func playlistsCardContent() -> NSView {
        let stack = pageStack()
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 26, left: 32, bottom: 36, right: 32)
        stack.addArrangedSubview(collectionHeader(
            title: t("playlists.title"),
            subtitle: t("playlists.subtitle"),
            actions: [
                ActionButton(title: t("playlists.create"), symbol: "plus", selected: true, target: self, action: #selector(createPlaylistPressed(_:)), minWidth: 116)
            ]
        ))

        let grid = NSGridView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.rowSpacing = 14
        grid.columnSpacing = 14
        grid.xPlacement = .leading
        grid.yPlacement = .top
        let visiblePlaylists = displayPlaylists.enumerated().filter { _, playlist in
            playlistMatchesSearch(playlist)
        }
        if visiblePlaylists.isEmpty {
            stack.addArrangedSubview(searchEmptyState())
            return stack
        }

        let cards = visiblePlaylists.map { index, playlist in
            collectionCard(
                symbol: "music.note.list",
                title: playlist.title,
                subtitle: String(format: t("playlists.count"), playlist.trackIDs.count),
                tag: index,
                action: #selector(playlistPressed(_:))
            )
        }
        let columns = 3
        for start in stride(from: 0, to: cards.count, by: columns) {
            var row = Array(cards[start..<min(start + columns, cards.count)])
            while row.count < columns {
                row.append(NSView())
            }
            grid.addRow(with: row)
        }
        stack.addArrangedSubview(grid)
        return stack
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
        button.toolTip = title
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
        let currentTrack = audioPlayer.currentTrack
        let hasTrack = currentTrack != nil
        let hasError = audioPlayer.errorMessage != nil

        let nowPlaying = PointingButton()
        nowPlaying.title = ""
        nowPlaying.toolTip = t("player.openLyrics")
        nowPlaying.target = self
        nowPlaying.action = #selector(nowPlayingPressed(_:))
        nowPlaying.isBordered = false
        nowPlaying.bezelStyle = .regularSquare
        nowPlaying.imagePosition = .noImage
        nowPlaying.isEnabled = hasTrack
        nowPlaying.wantsLayer = true
        nowPlaying.layer?.cornerRadius = 12
        nowPlaying.layer?.backgroundColor = NSColor.clear.cgColor
        nowPlaying.translatesAutoresizingMaskIntoConstraints = false

        let nowPlayingContent = NSStackView()
        nowPlayingContent.orientation = .horizontal
        nowPlayingContent.alignment = .centerY
        nowPlayingContent.spacing = 12
        nowPlayingContent.translatesAutoresizingMaskIntoConstraints = false
        nowPlaying.addSubview(nowPlayingContent)

        let cover = RoundedView(fillColor: hasTrack ? Palette.primaryContainer.withAlphaComponent(Palette.isDark ? 0.24 : 0.2) : Palette.surfaceHigh.withAlphaComponent(Palette.isDark ? 0.58 : 0.72), cornerRadius: 12)
        cover.layer?.borderWidth = 1
        cover.layer?.borderColor = Palette.outline.withAlphaComponent(0.2).cgColor
        cover.translatesAutoresizingMaskIntoConstraints = false

        let coverIcon = NSImageView(image: NSImage(systemSymbolName: hasError ? "exclamationmark.triangle" : "music.note", accessibilityDescription: nil) ?? NSImage())
        coverIcon.contentTintColor = hasTrack ? Palette.primary : Palette.secondaryText.withAlphaComponent(0.44)
        coverIcon.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(coverIcon)

        let info = NSStackView()
        info.orientation = .vertical
        info.spacing = 2
        let title = currentTrack?.title ?? t("player.empty.title")
        let subtitle = audioPlayer.errorMessage ?? currentTrack?.source ?? t("player.empty.subtitle")
        info.addArrangedSubview(label(title, size: 13, weight: .semibold, color: hasTrack ? Palette.text : Palette.text.withAlphaComponent(0.72)))
        info.addArrangedSubview(label(subtitle, size: 11, weight: .regular, color: hasError ? Palette.tertiary : Palette.secondaryText.withAlphaComponent(0.68)))
        if let lyricText = currentPlayerLyricText() {
            let lyricLabel = label(lyricText, size: 11, weight: .medium, color: Palette.primary)
            lyricLabel.maximumNumberOfLines = 1
            lyricLabel.lineBreakMode = .byTruncatingTail
            info.addArrangedSubview(lyricLabel)
        }

        nowPlayingContent.addArrangedSubview(cover)
        nowPlayingContent.addArrangedSubview(info)

        if hasTrack {
            nowPlayingContent.addArrangedSubview(DisabledSymbolButton(symbol: "chevron.right", tint: Palette.primary))
        }

        let controls = NSStackView()
        controls.orientation = .vertical
        controls.alignment = .centerX
        controls.spacing = 9
        controls.translatesAutoresizingMaskIntoConstraints = false

        let buttons = NSStackView()
        buttons.orientation = .horizontal
        buttons.alignment = .centerY
        buttons.spacing = 16
        if let currentTrack {
            buttons.addArrangedSubview(playlistActionButton(for: currentTrack, pointSize: 16))
        } else {
            buttons.addArrangedSubview(DisabledSymbolButton(symbol: "heart"))
        }
        buttons.addArrangedSubview(hasTrack ? SymbolButton(symbol: "backward.fill", pointSize: 17, tint: Palette.text, toolTip: t("player.previous"), target: self, action: #selector(previousPressed(_:))) : DisabledSymbolButton(symbol: "backward.fill", tint: Palette.text))
        buttons.addArrangedSubview(hasTrack ? SymbolButton(symbol: audioPlayer.isPlaying ? "pause.fill" : "play.fill", pointSize: 18, tint: .white, filled: true, toolTip: audioPlayer.isPlaying ? t("player.pause") : t("player.play"), target: self, action: #selector(playPausePressed(_:))) : DisabledSymbolButton(symbol: "play.fill", tint: Palette.text, filled: true))
        buttons.addArrangedSubview(hasTrack ? SymbolButton(symbol: "forward.fill", pointSize: 17, tint: Palette.text, toolTip: t("player.next"), target: self, action: #selector(nextPressed(_:))) : DisabledSymbolButton(symbol: "forward.fill", tint: Palette.text))

        let playbackModes = NSStackView()
        playbackModes.orientation = .horizontal
        playbackModes.alignment = .centerY
        playbackModes.spacing = 6
        playbackModes.addArrangedSubview(hasTrack ? SymbolButton(symbol: "shuffle", pointSize: 16, tint: audioPlayer.isShuffleEnabled ? Palette.primary : Palette.secondaryText, toolTip: audioPlayer.isShuffleEnabled ? t("player.shuffleOn") : t("player.shuffle"), target: self, action: #selector(shufflePressed(_:))) : DisabledSymbolButton(symbol: "shuffle"))
        playbackModes.addArrangedSubview(hasTrack ? SymbolButton(symbol: repeatSymbol(), pointSize: 16, tint: audioPlayer.repeatMode == .off ? Palette.secondaryText : Palette.primary, toolTip: repeatTooltip(), target: self, action: #selector(repeatPressed(_:))) : DisabledSymbolButton(symbol: "repeat"))
        buttons.addArrangedSubview(playbackModes)

        controls.addArrangedSubview(buttons)
        controls.addArrangedSubview(playerProgressControl(enabled: hasTrack))

        let extras = NSStackView()
        extras.orientation = .horizontal
        extras.alignment = .centerY
        extras.spacing = 9
        extras.translatesAutoresizingMaskIntoConstraints = false
        extras.addArrangedSubview(hasTrack ? SymbolButton(symbol: volumeSymbol(), pointSize: 16, tint: Palette.secondaryText, toolTip: audioPlayer.volume <= 0.01 ? t("player.unmute") : t("player.mute"), target: self, action: #selector(volumePressed(_:))) : DisabledSymbolButton(symbol: "speaker.wave.2"))
        extras.addArrangedSubview(playerVolumeControl(enabled: hasTrack))
        extras.addArrangedSubview(hasTrack ? SymbolButton(symbol: "list.bullet", pointSize: 16, tint: Palette.secondaryText, toolTip: t("player.queue.title"), target: self, action: #selector(queuePressed(_:))) : DisabledSymbolButton(symbol: "list.bullet"))
        extras.addArrangedSubview(DisabledSymbolButton(symbol: "hifispeaker.2"))

        [nowPlaying, controls, extras].forEach { bar.addSubview($0) }
        NSLayoutConstraint.activate([
            nowPlayingContent.leadingAnchor.constraint(equalTo: nowPlaying.leadingAnchor),
            nowPlayingContent.trailingAnchor.constraint(equalTo: nowPlaying.trailingAnchor),
            nowPlayingContent.topAnchor.constraint(equalTo: nowPlaying.topAnchor),
            nowPlayingContent.bottomAnchor.constraint(equalTo: nowPlaying.bottomAnchor),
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
            controls.widthAnchor.constraint(equalToConstant: 382),
            extras.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -28),
            extras.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            extras.widthAnchor.constraint(greaterThanOrEqualToConstant: 220)
        ])
        return bar
    }

    private func currentPlayerLyricText() -> String? {
        guard let track = audioPlayer.currentTrack,
              let lyrics = lyricsStore.lyrics(for: track) else {
            return nil
        }

        let lyricTime = currentLyricsTime()
        for (index, line) in lyrics.lines.enumerated() {
            let isLastLine = index == lyrics.lines.count - 1
            let nextTime = isLastLine ? TimeInterval.greatestFiniteMagnitude : lyrics.lines[index + 1].time
            if line.time <= lyricTime && lyricTime < nextTime {
                return line.text
            }
        }

        return nil
    }

    private func currentLyricsTime() -> TimeInterval {
        max(0, audioPlayer.currentTime + lyricsTimeOffset)
    }

    private func updateLyricsOffset(by delta: TimeInterval) {
        lyricsTimeOffset += delta
        refreshLyricsPage(force: true, rebuildBar: true)
    }

    private func refreshLyricsPage(force: Bool = false, rebuildBar: Bool = false) {
        if rebuildBar {
            rebuildPlayerBar()
        }
        guard currentPage == .nowPlaying else { return }
        let key = currentLyricsRenderKey()
        guard force || key != lastRenderedLyricsKey else { return }
        lastRenderedLyricsKey = key
        show(page: .nowPlaying)
    }

    private func currentLyricsRenderKey() -> String {
        guard let track = audioPlayer.currentTrack,
              let document = lyricsStore.lyrics(for: track) else {
            return "empty:\(audioPlayer.currentTrack?.id ?? "none")"
        }
        return "\(track.id):\(document.sourcePath):\(String(format: "%.1f", lyricsTimeOffset))"
    }

    private var isProgressInteractionRecent: Bool {
        ProcessInfo.processInfo.systemUptime - lastProgressInteractionTime < 0.35
    }

    private func makeNowPlayingPageContent() -> NSView {
        lastRenderedLyricsKey = currentLyricsRenderKey()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .width
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 18, left: 24, bottom: 28, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let header = NSStackView()
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 12
        header.translatesAutoresizingMaskIntoConstraints = false
        header.addArrangedSubview(SymbolButton(symbol: "chevron.left", pointSize: 16, tint: Palette.text, toolTip: t("player.back"), target: self, action: #selector(backFromNowPlayingPressed(_:))))
        header.addArrangedSubview(NSView())
        header.addArrangedSubview(lyricsTimingControls())
        stack.addArrangedSubview(header)
        stack.addArrangedSubview(lyricsPageContent())

        return stack
    }

    private func lyricsTimingControls() -> NSView {
        let controls = NSStackView()
        controls.orientation = .horizontal
        controls.alignment = .centerY
        controls.spacing = 6
        controls.translatesAutoresizingMaskIntoConstraints = false

        let offset = label(String(format: t("player.lyrics.offsetFormat"), lyricsTimeOffset), size: 11, weight: .medium, color: Palette.secondaryText)
        offset.alignment = .right
        offset.widthAnchor.constraint(equalToConstant: 78).isActive = true

        controls.addArrangedSubview(offset)
        controls.addArrangedSubview(SymbolButton(symbol: "minus", pointSize: 13, tint: Palette.secondaryText, toolTip: t("player.lyrics.delay"), target: self, action: #selector(lyricsLaterPressed(_:))))
        controls.addArrangedSubview(SymbolButton(symbol: "plus", pointSize: 13, tint: Palette.secondaryText, toolTip: t("player.lyrics.advance"), target: self, action: #selector(lyricsEarlierPressed(_:))))
        controls.addArrangedSubview(SymbolButton(symbol: "arrow.counterclockwise", pointSize: 13, tint: Palette.secondaryText, toolTip: t("player.lyrics.resetTiming"), target: self, action: #selector(lyricsResetTimingPressed(_:))))

        return controls
    }

    private func nowPlayingHero() -> NSView {
        let currentTrack = audioPlayer.currentTrack
        let card = RoundedView(fillColor: Palette.panel, cornerRadius: 10)
        card.layer?.borderWidth = 1
        card.layer?.borderColor = Palette.outline.withAlphaComponent(0.2).cgColor
        card.translatesAutoresizingMaskIntoConstraints = false

        let cover = GradientCoverView(colors: [
            Palette.primaryContainer.withAlphaComponent(Palette.isDark ? 0.75 : 0.65),
            Palette.primary.withAlphaComponent(Palette.isDark ? 0.72 : 0.82),
            Palette.tertiary.withAlphaComponent(0.48)
        ])
        cover.translatesAutoresizingMaskIntoConstraints = false

        let icon = NSImageView(image: NSImage(systemSymbolName: audioPlayer.errorMessage == nil ? "music.note" : "exclamationmark.triangle", accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = .white.withAlphaComponent(0.9)
        icon.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(icon)

        let titleLabel = label(currentTrack?.title ?? t("player.empty.title"), size: 14, weight: .semibold, color: Palette.text)
        titleLabel.maximumNumberOfLines = 2
        titleLabel.lineBreakMode = .byWordWrapping
        let subtitleLabel = label(audioPlayer.errorMessage ?? currentTrack?.source ?? t("player.empty.subtitle"), size: 11, weight: .regular, color: audioPlayer.errorMessage == nil ? Palette.secondaryText : Palette.tertiary)
        subtitleLabel.maximumNumberOfLines = 2
        subtitleLabel.lineBreakMode = .byWordWrapping

        let favoriteButton: NSView
        if let track = currentTrack {
            let isFavorite = libraryStore.isFavorite(track.id)
            favoriteButton = SymbolButton(
                symbol: isFavorite ? "heart.fill" : "heart",
                pointSize: 18,
                tint: isFavorite ? favoriteActiveTint : Palette.secondaryText,
                toolTip: t("playlists.addTo"),
                target: self,
                action: #selector(toggleFavoritePressed(_:))
            )
        } else {
            favoriteButton = DisabledSymbolButton(symbol: "heart", pointSize: 18)
        }
        favoriteButton.translatesAutoresizingMaskIntoConstraints = false

        [cover, titleLabel, subtitleLabel, favoriteButton].forEach { card.addSubview($0) }
        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalToConstant: 192),
            card.heightAnchor.constraint(equalToConstant: 260),
            cover.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            cover.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            cover.widthAnchor.constraint(equalToConstant: 132),
            cover.heightAnchor.constraint(equalToConstant: 132),
            icon.widthAnchor.constraint(equalToConstant: 36),
            icon.heightAnchor.constraint(equalToConstant: 36),
            icon.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            titleLabel.topAnchor.constraint(equalTo: cover.bottomAnchor, constant: 12),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            favoriteButton.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            favoriteButton.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 8)
        ])
        return card
    }

    private func lyricsPageContent() -> NSView {
        activeLyricsLineView = nil
        activeLyricsText = ""
        lyricLineViews.removeAll()
        renderedLyricsActiveIndex = nil
        lyricsScrollView = nil
        lyricsDocumentView = nil

        let container = RoundedView(fillColor: Palette.panel, cornerRadius: 14)
        container.layer?.borderWidth = 1
        container.layer?.borderColor = Palette.outline.withAlphaComponent(0.14).cgColor
        container.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .width
        stack.spacing = 0
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 22, bottom: 16, right: 22)
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)

        let body: NSView
        guard let track = audioPlayer.currentTrack else {
            body = panelEmptyState(symbol: "music.mic", title: t("player.lyrics.empty.title"), subtitle: t("player.lyrics.empty.subtitle"))
            stack.addArrangedSubview(body)
            constrainLyricsContainer(container, stack: stack, body: body)
            return container
        }
        guard let document = lyricsStore.lyrics(for: track) else {
            body = panelEmptyState(symbol: "text.quote", title: t("player.lyrics.none.title"), subtitle: t("player.lyrics.none.subtitle"))
            stack.addArrangedSubview(body)
            constrainLyricsContainer(container, stack: stack, body: body)
            return container
        }

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.verticalScrollElasticity = .allowed
        scroll.horizontalScrollElasticity = .none
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        lyricsScrollView = scroll

        let lyricsStack = NSStackView()
        lyricsStack.orientation = .vertical
        lyricsStack.alignment = .centerX
        lyricsStack.spacing = 16
        lyricsStack.edgeInsets = NSEdgeInsets(top: 126, left: 0, bottom: 150, right: 0)
        lyricsStack.translatesAutoresizingMaskIntoConstraints = false

        let activeIndex = document.activeLineIndex(at: currentLyricsTime())
        renderedLyricsActiveIndex = activeIndex
        for (index, line) in document.lines.enumerated() {
            let active = index == activeIndex
            let distance = activeIndex.map { abs(index - $0) } ?? 3
            let nextTime = document.lines.indices.contains(index + 1) ? document.lines[index + 1].time : audioPlayer.duration
            let reveal = active ? lyricRevealProgress(text: line.text, start: line.time, end: normalizedLyricsEndTime(start: line.time, candidateEnd: nextTime, text: line.text)) : 0
            let lineView = KaraokeLyricLineView(text: line.text, active: active, distanceFromActive: distance, revealProgress: reveal)
            lineView.widthAnchor.constraint(lessThanOrEqualToConstant: 680).isActive = true
            if active {
                activeLyricsLineView = lineView
                activeLyricsText = line.text
                activeLyricsStartTime = line.time
                activeLyricsEndTime = normalizedLyricsEndTime(start: line.time, candidateEnd: nextTime, text: line.text)
            }
            lyricLineViews.append(lineView)
            lyricsStack.addArrangedSubview(lineView)
        }

        let documentView = FlippedDocumentView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(lyricsStack)
        scroll.documentView = documentView
        lyricsDocumentView = documentView
        lyricLineViews.forEach { lineView in
            let responsiveWidth = lineView.widthAnchor.constraint(equalTo: documentView.widthAnchor, constant: -56)
            responsiveWidth.priority = .defaultHigh
            responsiveWidth.isActive = true
        }

        NSLayoutConstraint.activate([
            documentView.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            documentView.heightAnchor.constraint(greaterThanOrEqualTo: scroll.contentView.heightAnchor),
            lyricsStack.centerXAnchor.constraint(equalTo: documentView.centerXAnchor),
            lyricsStack.leadingAnchor.constraint(greaterThanOrEqualTo: documentView.leadingAnchor, constant: 28),
            lyricsStack.trailingAnchor.constraint(lessThanOrEqualTo: documentView.trailingAnchor, constant: -28),
            lyricsStack.topAnchor.constraint(equalTo: documentView.topAnchor),
            lyricsStack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor)
        ])

        if let activeIndex {
            DispatchQueue.main.async { [weak self] in
                self?.scrollLyricsToActiveLine(index: activeIndex, animated: false)
            }
        }
        body = scroll
        stack.addArrangedSubview(body)
        constrainLyricsContainer(container, stack: stack, body: body)
        return container
    }

    private func updateActiveLyricsHighlight() {
        updateLyricsVisualState()
    }

    private func updateLyricsVisualState() {
        guard currentPage == .nowPlaying,
              let track = audioPlayer.currentTrack,
              let document = lyricsStore.lyrics(for: track),
              lyricLineViews.count == document.lines.count else { return }

        let activeIndex = document.activeLineIndex(at: currentLyricsTime())
        if activeIndex != renderedLyricsActiveIndex {
            renderedLyricsActiveIndex = activeIndex
            for (index, lineView) in lyricLineViews.enumerated() {
                let distance = activeIndex.map { abs(index - $0) } ?? 3
                lineView.update(active: index == activeIndex, distanceFromActive: distance)
            }
            configureActiveLyricsLine(document: document, activeIndex: activeIndex)
            if let activeIndex {
                scrollLyricsToActiveLine(index: activeIndex, animated: true)
            }
        }

        guard let activeLyricsLineView else { return }
        activeLyricsLineView.updateRevealProgress(lyricRevealProgress(text: activeLyricsText, start: activeLyricsStartTime, end: activeLyricsEndTime))
    }

    private func configureActiveLyricsLine(document: LyricsDocument, activeIndex: Int?) {
        guard let activeIndex, document.lines.indices.contains(activeIndex), lyricLineViews.indices.contains(activeIndex) else {
            activeLyricsLineView = nil
            activeLyricsText = ""
            return
        }
        let line = document.lines[activeIndex]
        let nextTime = document.lines.indices.contains(activeIndex + 1) ? document.lines[activeIndex + 1].time : audioPlayer.duration
        activeLyricsLineView = lyricLineViews[activeIndex]
        activeLyricsText = line.text
        activeLyricsStartTime = line.time
        activeLyricsEndTime = normalizedLyricsEndTime(start: line.time, candidateEnd: nextTime, text: line.text)
        activeLyricsLineView?.updateRevealProgress(lyricRevealProgress(text: activeLyricsText, start: activeLyricsStartTime, end: activeLyricsEndTime))
    }

    private func lyricRevealProgress(text: String, start: TimeInterval, end: TimeInterval) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let duration = max(0.4, end - start)
        return CGFloat(max(0, min(1, (currentLyricsTime() - start) / duration)))
    }

    private func normalizedLyricsEndTime(start: TimeInterval, candidateEnd: TimeInterval, text: String) -> TimeInterval {
        let fallbackDuration = max(2.2, min(7.0, Double(max(text.count, 1)) * 0.22))
        guard candidateEnd.isFinite, candidateEnd > start + 0.25 else {
            return start + fallbackDuration
        }
        return max(start + 0.4, min(candidateEnd, start + max(fallbackDuration, 10.0)))
    }

    private func scrollLyricsToActiveLine(index: Int, animated: Bool) {
        guard lyricLineViews.indices.contains(index),
              let scroll = lyricsScrollView,
              let documentView = lyricsDocumentView else { return }
        documentView.layoutSubtreeIfNeeded()
        scroll.layoutSubtreeIfNeeded()
        let activeView = lyricLineViews[index]
        let activeRect = activeView.convert(activeView.bounds, to: documentView)
        guard index == 0 || activeRect.midY > 1 else { return }

        let maxY = max(0, documentView.bounds.height - scroll.contentView.bounds.height)
        let currentY = scroll.contentView.bounds.origin.y
        let targetY = min(maxY, max(0, activeRect.midY - scroll.contentView.bounds.height * 0.44))
        guard abs(currentY - targetY) > 1 else { return }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? 0.32 : 0
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            scroll.contentView.animator().setBoundsOrigin(NSPoint(x: 0, y: targetY))
        } completionHandler: {
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }

    private func constrainLyricsContainer(_ container: NSView, stack: NSView, body: NSView) {
        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(greaterThanOrEqualToConstant: 420),
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 430),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            body.heightAnchor.constraint(greaterThanOrEqualToConstant: 388)
        ])
    }

    private func panelEmptyState(symbol: String, title: String, subtitle: String) -> NSView {
        let view = RoundedView(fillColor: Palette.panel, cornerRadius: 10)
        view.layer?.borderWidth = 1
        view.layer?.borderColor = Palette.outline.withAlphaComponent(0.18).cgColor
        view.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = Palette.secondaryText.withAlphaComponent(0.58)
        icon.translatesAutoresizingMaskIntoConstraints = false
        let titleLabel = label(title, size: 13, weight: .semibold, color: Palette.text)
        let subtitleLabel = label(subtitle, size: 11, weight: .regular, color: Palette.secondaryText)
        subtitleLabel.maximumNumberOfLines = 3
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.alignment = .center

        stack.addArrangedSubview(icon)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(subtitleLabel)

        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24),
            subtitleLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 236),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -18)
        ])
        return view
    }

    private func playerProgressControl(enabled: Bool) -> NSView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false

        row.addArrangedSubview(playerTimeLabel(timeString(audioPlayer.currentTime), alignment: .right, enabled: enabled))
        let slider = PlayerSlider(value: enabled ? audioPlayer.progress : 0, toolTip: t("player.progress"), target: enabled ? self : nil, action: enabled ? #selector(progressChanged(_:)) : nil)
        row.addArrangedSubview(slider)
        row.addArrangedSubview(playerTimeLabel(timeString(audioPlayer.duration), alignment: .left, enabled: enabled))

        NSLayoutConstraint.activate([
            row.widthAnchor.constraint(equalToConstant: 382),
            slider.widthAnchor.constraint(equalToConstant: 290)
        ])
        return row
    }

    private func playerTimeLabel(_ text: String, alignment: NSTextAlignment, enabled: Bool) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        field.textColor = Palette.secondaryText.withAlphaComponent(enabled ? 0.74 : 0.42)
        field.alignment = alignment
        field.lineBreakMode = .byClipping
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 38).isActive = true
        return field
    }

    private func playerVolumeControl(enabled: Bool) -> NSView {
        let slider = PlayerSlider(value: enabled ? CGFloat(audioPlayer.volume) : 0, trackHeight: 4, toolTip: t("player.volume"), target: enabled ? self : nil, action: enabled ? #selector(volumeChanged(_:)) : nil)
        slider.widthAnchor.constraint(equalToConstant: 78).isActive = true
        return slider
    }

    private func repeatSymbol() -> String {
        audioPlayer.repeatMode == .one ? "repeat.1" : "repeat"
    }

    private func repeatTooltip() -> String {
        switch audioPlayer.repeatMode {
        case .off:
            return t("player.order.sequence")
        case .all:
            return t("player.order.repeatAll")
        case .one:
            return t("player.order.repeatOne")
        }
    }

    private func volumeSymbol() -> String {
        if audioPlayer.volume <= 0.01 { return "speaker.slash" }
        if audioPlayer.volume < 0.45 { return "speaker.wave.1" }
        return "speaker.wave.2"
    }

    private func timeString(_ time: TimeInterval) -> String {
        guard time.isFinite, time > 0 else { return "0:00" }
        let totalSeconds = Int(time.rounded(.down))
        return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
    }

    private func rebuildPlayerBar() {
        guard let oldPlayerBar = playerBar else { return }
        let newPlayerBar = makePlayerBar()
        newPlayerBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(newPlayerBar)
        playerBar = newPlayerBar
        NSLayoutConstraint.deactivate(playerBarConstraints)
        oldPlayerBar.removeFromSuperview()

        playerBarConstraints = [
            sidebar.bottomAnchor.constraint(equalTo: newPlayerBar.topAnchor),
            mainArea.bottomAnchor.constraint(equalTo: newPlayerBar.topAnchor),
            newPlayerBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            newPlayerBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            newPlayerBar.bottomAnchor.constraint(equalTo: bottomAnchor),
            newPlayerBar.heightAnchor.constraint(equalToConstant: playerHeight)
        ]
        NSLayoutConstraint.activate(playerBarConstraints)
    }

    private func updateProgressTimer() {
        progressTimer?.invalidate()
        guard audioPlayer.isPlaying else {
            progressTimer = nil
            return
        }
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            if now - self.lastPlayerBarRenderTime >= 0.25, !self.isProgressInteractionRecent {
                self.rebuildPlayerBar()
                self.lastPlayerBarRenderTime = now
            }
            self.updateActiveLyricsHighlight()
            self.refreshLyricsPage()
        }
    }

    private func navButton(_ symbol: String, _ title: String, page: Page) -> SidebarNavButton {
        let button = SidebarNavButton(symbol: symbol, title: title, tag: page.rawValue, target: self, action: #selector(navButtonPressed(_:)))
        navButtons[page] = button
        return button
    }

    private func sidebarTreeButton(symbol: String, title: String, tag: Int, selected: Bool = false, action: Selector) -> SidebarTreeButton {
        SidebarTreeButton(symbol: symbol, title: title, tag: tag, selected: selected, target: self, action: action)
    }

    private func isSelectedLibraryFolder(_ folderID: String) -> Bool {
        guard currentPage == .library else { return false }
        if case let .libraryFolder(selectedID) = detailSelection {
            return selectedID == folderID
        }
        return false
    }

    private func isSelectedPlaylist(_ playlistID: String) -> Bool {
        guard currentPage == .playlists else { return false }
        if case let .playlist(selectedID) = detailSelection {
            return selectedID == playlistID
        }
        return false
    }

    private var displayPlaylists: [MusicPlaylist] {
        let customPlaylists = libraryStore.playlists.filter { $0.id != MusicLibraryStore.favoritesPlaylistID }
        guard !libraryStore.tracks.isEmpty || !customPlaylists.isEmpty else { return [] }
        let defaultFavorites = MusicPlaylist(
            id: MusicLibraryStore.favoritesPlaylistID,
            title: t("playlists.default"),
            trackIDs: Array(libraryStore.favoriteTrackIDs),
            createdAt: Date(timeIntervalSince1970: 0)
        )
        return [defaultFavorites] + customPlaylists
    }

    private var favoriteActiveTint: NSColor {
        Palette.primary
    }

    private var trimmedSearchQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        !trimmedSearchQuery.isEmpty
    }

    private func filteredTracks(_ tracks: [MusicTrack]) -> [MusicTrack] {
        guard isSearching else { return tracks }
        return tracks.filter { trackMatchesSearch($0) }
    }

    private func trackMatchesSearch(_ track: MusicTrack) -> Bool {
        let query = trimmedSearchQuery
        return track.title.localizedCaseInsensitiveContains(query)
            || track.artist.localizedCaseInsensitiveContains(query)
            || track.source.localizedCaseInsensitiveContains(query)
            || track.fileExtension.localizedCaseInsensitiveContains(query)
            || track.path.localizedCaseInsensitiveContains(query)
    }

    private func playlistMatchesSearch(_ playlist: MusicPlaylist) -> Bool {
        guard isSearching else { return true }
        return playlist.title.localizedCaseInsensitiveContains(trimmedSearchQuery)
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
    static let audioPlaybackDidChange = Notification.Name("pndotMusicAudioPlaybackDidChange")
    static let libraryFavoritesDidChange = Notification.Name("pndotMusicLibraryFavoritesDidChange")
    static let libraryPlaylistsDidChange = Notification.Name("pndotMusicLibraryPlaylistsDidChange")
}
