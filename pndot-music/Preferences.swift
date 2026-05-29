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

    private let languageKey = "app.language"
    private let themeKey = "app.theme"

    var language: AppLanguage {
        get {
            guard let raw = UserDefaults.standard.string(forKey: languageKey),
                  let language = AppLanguage(rawValue: raw) else {
                return .chinese
            }
            return language
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: languageKey) }
    }

    var theme: AppTheme {
        get {
            guard let raw = UserDefaults.standard.string(forKey: themeKey),
                  let theme = AppTheme(rawValue: raw) else {
                return .light
            }
            return theme
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: themeKey) }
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
        "nav.playlists": "歌单",
        "nav.settings": "设置",
        "search.placeholder": "搜索资料库...",
        "library.title": "你的资料库",
        "library.empty.title": "还没有音乐",
        "library.empty.subtitle": "选择你的音乐文件夹，或导入单独的音乐文件开始建立资料库。",
        "library.chooseFolder": "选择音乐文件夹",
        "library.importMusic": "导入音乐",
        "playlists.empty.title": "还没有歌单",
        "playlists.empty.subtitle": "导入音乐后，你可以把喜欢的歌曲整理成歌单。",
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
        "now.track": "Aqueous Echoes",
        "now.artist": "Lumina Ray",
        "menu.quit": "退出 pndot music",
        "menu.window": "窗口",
        "menu.bringAllFront": "全部移到前面"
    ]

    private static let en: [String: String] = [
        "library.section": "Library",
        "nav.library": "Library",
        "nav.playlists": "Playlists",
        "nav.settings": "Settings",
        "search.placeholder": "Search library...",
        "library.title": "Your Library",
        "library.empty.title": "No music yet",
        "library.empty.subtitle": "Choose your music folder or import audio files to start building your library.",
        "library.chooseFolder": "Choose Music Folder",
        "library.importMusic": "Import Music",
        "playlists.empty.title": "No playlists yet",
        "playlists.empty.subtitle": "After importing music, you can organize favorite tracks into playlists.",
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
        "now.track": "Aqueous Echoes",
        "now.artist": "Lumina Ray",
        "menu.quit": "Quit pndot music",
        "menu.window": "Window",
        "menu.bringAllFront": "Bring All to Front"
    ]
}
