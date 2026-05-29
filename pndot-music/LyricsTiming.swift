import Foundation

struct LyricsTiming {
    static func revealProgress(for line: LyricsLine, at time: TimeInterval, end: TimeInterval) -> CGFloat {
        guard !line.text.isEmpty else { return 0 }
        if let timedProgress = timedWordRevealProgress(for: line, at: time, end: end) {
            return timedProgress
        }

        let duration = max(0.4, end - line.time)
        return clampedProgress((time - line.time) / duration)
    }

    static func normalizedEndTime(start: TimeInterval, candidateEnd: TimeInterval, text: String) -> TimeInterval {
        let fallbackDuration = estimatedSingingDuration(for: text)
        guard candidateEnd.isFinite, candidateEnd > start + 0.25 else {
            return start + fallbackDuration
        }

        let gap = candidateEnd - start
        if gap > fallbackDuration * 2.2, gap - fallbackDuration > 2.0 {
            return start + fallbackDuration
        }
        return max(start + 0.45, candidateEnd)
    }

    static func timedWordRevealProgress(for line: LyricsLine, at time: TimeInterval, end: TimeInterval) -> CGFloat? {
        let timings = line.wordTimings
            .filter { $0.characterIndex >= 0 && $0.characterIndex < line.text.count }
            .sorted { $0.time < $1.time }
        guard !timings.isEmpty else { return nil }

        let total = CGFloat(max(line.text.count, 1))
        guard time >= timings[0].time else { return 0 }

        for index in timings.indices.dropLast() {
            let current = timings[index]
            let next = timings[index + 1]
            guard time < next.time else { continue }

            let duration = max(0.08, next.time - current.time)
            let local = clampedProgress((time - current.time) / duration)
            let startProgress = CGFloat(current.characterIndex) / total
            let endProgress = CGFloat(next.characterIndex) / total
            return clamped(startProgress + (endProgress - startProgress) * local)
        }

        guard let last = timings.last else { return nil }
        let startProgress = CGFloat(last.characterIndex) / total
        let duration = max(0.2, end - last.time)
        let local = clampedProgress((time - last.time) / duration)
        return clamped(startProgress + (1 - startProgress) * local)
    }

    static func estimatedSingingDuration(for text: String) -> TimeInterval {
        var cjkCount = 0
        var latinCharacterCount = 0
        var punctuationCount = 0

        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x4E00...0x9FFF, 0x3400...0x4DBF, 0x3040...0x30FF, 0xAC00...0xD7AF:
                cjkCount += 1
            case 65...90, 97...122, 48...57:
                latinCharacterCount += 1
            case 0x3000...0x303F, 0xFF00...0xFFEF, 33...47, 58...64:
                punctuationCount += 1
            default:
                continue
            }
        }

        let latinWords = max(0.0, Double(latinCharacterCount) / 4.2)
        let estimated = Double(cjkCount) * 0.32 + latinWords * 0.58 + Double(punctuationCount) * 0.08 + 0.55
        return max(0.75, min(6.5, estimated))
    }

    private static func clampedProgress(_ value: TimeInterval) -> CGFloat {
        clamped(CGFloat(value))
    }

    private static func clamped(_ value: CGFloat) -> CGFloat {
        max(0, min(1, value))
    }
}
