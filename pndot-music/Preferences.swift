import Cocoa

enum AppLanguage: String {
    case chinese = "zh-Hans"
    case english = "en"
}

enum AppTheme: String {
    case system
    case light
    case dark
}

final class AppPreferences {
    static let shared = AppPreferences()

    var language: AppLanguage {
        get {
            guard let raw = UserDefaults.standard.string(forKey: AppDefaults.Keys.language),
                  let language = AppLanguage(rawValue: raw) else {
                return .chinese
            }
            return language
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: AppDefaults.Keys.language) }
    }

    var theme: AppTheme {
        get {
            guard let raw = UserDefaults.standard.string(forKey: AppDefaults.Keys.theme),
                  let theme = AppTheme(rawValue: raw) else {
                return .light
            }
            return theme
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: AppDefaults.Keys.theme) }
    }
}

enum L10n {
    static func text(_ key: String) -> String {
        let table = AppPreferences.shared.language == .chinese ? zhHans : en
        return table[key] ?? en[key] ?? key
    }

    private static let zhHans: [String: String] = [
        "library.section": "资料库",
        "nav.library": "资料库",
        "nav.settings": "设置",
        "search.placeholder": "搜索资料库...",
        "search.clear": "清空搜索",
        "search.results": "%d 个结果",
        "search.empty.title": "未找到结果",
        "search.empty.subtitle": "没有匹配“%@”的内容。",
        "library.title": "你的资料库",
        "library.empty.title": "还没有音乐",
        "library.empty.subtitle": "选择你的音乐文件夹，或导入单独的音乐文件开始建立资料库。",
        "library.chooseFolder": "选择音乐文件夹",
        "library.importMusic": "导入音乐",
        "library.unknownArtist": "未知艺人",
        "library.importedTitle": "资料库",
        "library.importedSubtitle": "%d 首歌曲已加入资料库",
        "library.tracks": "歌曲",
        "library.folders": "音乐文件夹",
        "library.folderCount": "%d 首歌曲",
        "library.importedFiles": "导入的音乐",
        "library.allFolders": "全部文件夹",
        "library.addMore": "继续导入",
        "library.scanFolder": "扫描文件夹",
        "library.trackName": "歌曲",
        "library.source": "来源",
        "library.kind": "格式",
        "common.create": "创建",
        "common.cancel": "取消",
        "appearance.title": "外观",
        "appearance.subtitle": "自定义界面显示方式。",
        "language.title": "语言",
        "language.subtitle": "选择应用界面语言。默认使用中文。",
        "language.zh": "中文",
        "language.zh.full": "简体中文",
        "language.en": "English",
        "theme.title": "视觉主题",
        "theme.subtitle": "切换浅色或深色界面主题。",
        "theme.system": "跟随系统",
        "theme.light.short": "浅色",
        "theme.dark.short": "深色",
        "player.empty.title": "未播放音乐",
        "player.empty.subtitle": "从资料库选择一首歌曲开始播放",
        "player.error.missing": "文件不存在，可能已被移动或删除",
        "player.error.unsupported": "暂不支持播放 %@ 格式",
        "player.nowPlaying": "正在播放",
        "player.lyrics": "歌词",
        "player.lyrics.empty.title": "暂无播放",
        "player.lyrics.empty.subtitle": "播放一首本地音乐后，这里会显示匹配到的歌词。",
        "player.lyrics.none.title": "未找到歌词",
        "player.lyrics.none.subtitle": "将同名或包含歌曲名的 .lrc 文件放在音乐同目录即可显示。",
        "player.lyrics.offsetFormat": "偏移 %.1fs",
        "player.lyrics.advance": "歌词提前 0.5 秒",
        "player.lyrics.delay": "歌词延后 0.5 秒",
        "player.lyrics.resetTiming": "重置歌词同步",
        "player.queue.title": "播放队列",
        "player.queue.empty.title": "队列为空",
        "player.queue.empty.subtitle": "从资料库双击歌曲后，当前列表会成为播放队列。",
        "player.shuffle": "随机播放",
        "player.shuffleOn": "关闭随机播放",
        "player.previous": "上一首",
        "player.next": "下一首",
        "player.play": "播放",
        "player.pause": "暂停",
        "player.order.sequence": "顺序播放",
        "player.order.repeatAll": "列表循环",
        "player.order.repeatOne": "单曲循环",
        "player.order.shuffle": "随机播放",
        "player.volume": "音量",
        "player.mute": "静音",
        "player.unmute": "取消静音",
        "player.progress": "播放进度",
        "player.openLyrics": "打开歌词播放页",
        "player.floatingLyrics": "浮动歌词",
        "player.floating.pin": "固定浮动歌词",
        "player.floating.unpin": "取消固定浮动歌词",
        "player.floating.rewind": "快退 15 秒",
        "player.floating.forward": "快进 15 秒",
        "player.floating.close": "关闭浮动歌词",
        "player.back": "返回",
        "topbar.device": "设备",
        "topbar.device.system": "系统默认输出",
        "topbar.device.builtIn": "内置扬声器",
        "topbar.device.external": "外接音频设备",
        "topbar.device.current": "播放设备：%@",
        "topbar.cast": "隔空播放",
        "topbar.cast.on": "关闭隔空播放",
        "topbar.more": "更多操作",
        "player.deleteCurrent": "删除当前歌曲",
        "menu.quit": "退出 pndot music",
        "menu.edit": "编辑",
        "menu.undo": "撤销",
        "menu.redo": "重做",
        "menu.cut": "剪切",
        "menu.copy": "复制",
        "menu.paste": "粘贴",
        "menu.selectAll": "全选",
        "menu.window": "窗口",
        "menu.bringAllFront": "全部移到前面"
    ]

    private static let en: [String: String] = [
        "library.section": "Library",
        "nav.library": "Library",
        "nav.settings": "Settings",
        "search.placeholder": "Search library...",
        "search.clear": "Clear search",
        "search.results": "%d results",
        "search.empty.title": "No results",
        "search.empty.subtitle": "No content matches \"%@\".",
        "library.title": "Your Library",
        "library.empty.title": "No music yet",
        "library.empty.subtitle": "Choose your music folder or import audio files to start building your library.",
        "library.chooseFolder": "Choose Music Folder",
        "library.importMusic": "Import Music",
        "library.unknownArtist": "Unknown Artist",
        "library.importedTitle": "Library",
        "library.importedSubtitle": "%d tracks added to your library",
        "library.tracks": "Tracks",
        "library.folders": "Music Folders",
        "library.folderCount": "%d tracks",
        "library.importedFiles": "Imported Music",
        "library.allFolders": "All Folders",
        "library.addMore": "Import More",
        "library.scanFolder": "Scan Folder",
        "library.trackName": "Track",
        "library.source": "Source",
        "library.kind": "Kind",
        "common.create": "Create",
        "common.cancel": "Cancel",
        "appearance.title": "Appearance",
        "appearance.subtitle": "Customize how the interface is displayed.",
        "language.title": "Language",
        "language.subtitle": "Choose the app interface language. Chinese is the default.",
        "language.zh": "中文",
        "language.zh.full": "简体中文",
        "language.en": "English",
        "theme.title": "Visual Theme",
        "theme.subtitle": "Switch between light and dark interface themes.",
        "theme.system": "System",
        "theme.light.short": "Light",
        "theme.dark.short": "Dark",
        "player.empty.title": "Nothing Playing",
        "player.empty.subtitle": "Choose a song from your library to start",
        "player.error.missing": "File not found. It may have been moved or deleted.",
        "player.error.unsupported": "%@ playback is not supported yet",
        "player.nowPlaying": "Now Playing",
        "player.lyrics": "Lyrics",
        "player.lyrics.empty.title": "Nothing playing",
        "player.lyrics.empty.subtitle": "Play a local track to show matching lyrics here.",
        "player.lyrics.none.title": "No lyrics found",
        "player.lyrics.none.subtitle": "Place a same-name or title-matching .lrc file next to the music file.",
        "player.lyrics.offsetFormat": "Offset %.1fs",
        "player.lyrics.advance": "Advance lyrics by 0.5s",
        "player.lyrics.delay": "Delay lyrics by 0.5s",
        "player.lyrics.resetTiming": "Reset lyric timing",
        "player.queue.title": "Queue",
        "player.queue.empty.title": "Queue is empty",
        "player.queue.empty.subtitle": "Double-click a library track to use the current list as the queue.",
        "player.shuffle": "Shuffle",
        "player.shuffleOn": "Turn Shuffle Off",
        "player.previous": "Previous",
        "player.next": "Next",
        "player.play": "Play",
        "player.pause": "Pause",
        "player.order.sequence": "Sequential Play",
        "player.order.repeatAll": "Repeat All",
        "player.order.repeatOne": "Repeat One",
        "player.order.shuffle": "Shuffle",
        "player.volume": "Volume",
        "player.mute": "Mute",
        "player.unmute": "Unmute",
        "player.progress": "Playback progress",
        "player.openLyrics": "Open lyrics view",
        "player.floatingLyrics": "Floating Lyrics",
        "player.floating.pin": "Pin floating lyrics",
        "player.floating.unpin": "Unpin floating lyrics",
        "player.floating.rewind": "Rewind 15 seconds",
        "player.floating.forward": "Forward 15 seconds",
        "player.floating.close": "Close floating lyrics",
        "player.back": "Back",
        "topbar.device": "Device",
        "topbar.device.system": "System Output",
        "topbar.device.builtIn": "Built-in Speakers",
        "topbar.device.external": "External Audio Device",
        "topbar.device.current": "Output device: %@",
        "topbar.cast": "AirPlay",
        "topbar.cast.on": "Turn AirPlay Off",
        "topbar.more": "More actions",
        "player.deleteCurrent": "Delete Current Track",
        "menu.quit": "Quit pndot music",
        "menu.edit": "Edit",
        "menu.undo": "Undo",
        "menu.redo": "Redo",
        "menu.cut": "Cut",
        "menu.copy": "Copy",
        "menu.paste": "Paste",
        "menu.selectAll": "Select All",
        "menu.window": "Window",
        "menu.bringAllFront": "Bring All to Front"
    ]
}
