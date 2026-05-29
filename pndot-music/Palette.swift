import Cocoa

enum Palette {
    static var isDark: Bool {
        switch AppPreferences.shared.theme {
        case .dark:
            return true
        case .light:
            return false
        case .system:
            let match = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua
        }
    }
    static var background: NSColor { isDark ? NSColor(hex: 0x171d1b) : NSColor(hex: 0xf5fbf7) }
    static var surface: NSColor { isDark ? NSColor(hex: 0x252b29) : NSColor(hex: 0xeaefec) }
    static var surfaceHigh: NSColor { isDark ? NSColor(hex: 0x3a4240) : NSColor(hex: 0xdee4e1) }
    static var surfaceLow: NSColor { isDark ? NSColor(hex: 0x202624) : NSColor(hex: 0xf0f5f2) }
    static var primary: NSColor { isDark ? NSColor(hex: 0x6ad9c4) : NSColor(hex: 0x006b5d) }
    static var primaryContainer: NSColor { isDark ? NSColor(hex: 0x00584c) : NSColor(hex: 0x63d2bd) }
    static var text: NSColor { isDark ? NSColor(hex: 0xedf2ef) : NSColor(hex: 0x171d1b) }
    static var secondaryText: NSColor { isDark ? NSColor(hex: 0xbcc9c5) : NSColor(hex: 0x3d4946) }
    static var outline: NSColor { isDark ? NSColor(hex: 0x5f6d69) : NSColor(hex: 0xbcc9c5) }
    static var tertiary: NSColor { isDark ? NSColor(hex: 0xffb787) : NSColor(hex: 0x8d4e20) }
    static var panel: NSColor { isDark ? NSColor(hex: 0x2c3230, alpha: 0.76) : NSColor.white.withAlphaComponent(0.48) }
}

extension NSColor {
    convenience init(hex: Int, alpha: CGFloat = 1) {
        self.init(
            calibratedRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: alpha
        )
    }
}
