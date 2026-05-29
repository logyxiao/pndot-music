import Foundation

struct LyricsLine: Equatable {
    let time: TimeInterval
    let text: String
    let wordTimings: [LyricsWordTiming]
}

struct LyricsWordTiming: Equatable {
    let time: TimeInterval
    let characterIndex: Int
}

struct LyricsDocument: Equatable {
    let sourcePath: String
    let timingOffset: TimeInterval
    let lines: [LyricsLine]

    func activeLineIndex(at time: TimeInterval) -> Int? {
        guard !lines.isEmpty else { return nil }
        var activeIndex = 0
        for (index, line) in lines.enumerated() {
            if line.time <= time {
                activeIndex = index
            } else {
                break
            }
        }
        return activeIndex
    }
}

final class LyricsStore {
    static let shared = LyricsStore()

    private var cache: [String: LyricsDocument?] = [:]

    private init() {}

    func lyrics(for track: MusicTrack) -> LyricsDocument? {
        if let cached = cache[track.id] {
            return cached
        }

        let document = locateLyrics(for: track).flatMap { parseLyrics(at: $0) }
        cache[track.id] = document
        return document
    }

    private func locateLyrics(for track: MusicTrack) -> URL? {
        let audioURL = track.fileURL
        let folderURL = audioURL.deletingLastPathComponent()
        let exactURL = folderURL.appendingPathComponent(audioURL.deletingPathExtension().lastPathComponent).appendingPathExtension("lrc")
        if FileManager.default.fileExists(atPath: exactURL.path) {
            return exactURL
        }

        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        let candidates = urls.filter { $0.pathExtension.lowercased() == "lrc" }
        let normalizedTrackStem = normalize(audioURL.deletingPathExtension().lastPathComponent)
        if let match = candidates.first(where: { normalize($0.deletingPathExtension().lastPathComponent) == normalizedTrackStem }) {
            return match
        }

        let parts = track.title.split(separator: "-", omittingEmptySubsequences: true).map { normalize(String($0)) }
        guard let titlePart = parts.first, !titlePart.isEmpty else { return nil }
        let artistPart = parts.indices.contains(1) ? parts[1] : ""

        return candidates.first { url in
            let candidate = normalize(url.deletingPathExtension().lastPathComponent)
            if !artistPart.isEmpty {
                return candidate.contains(titlePart) && candidate.contains(artistPart)
            }
            return candidate.contains(titlePart)
        }
    }

    private func parseLyrics(at url: URL) -> LyricsDocument? {
        guard let content = readText(at: url) else { return nil }
        let timingOffset = parseDocumentOffset(in: content)
        let lines = content
            .components(separatedBy: .newlines)
            .flatMap { parseLine($0, timingOffset: timingOffset) }
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.time < $1.time }

        guard !lines.isEmpty else { return nil }
        return LyricsDocument(sourcePath: url.path, timingOffset: timingOffset, lines: lines)
    }

    private func parseLine(_ rawLine: String, timingOffset: TimeInterval) -> [LyricsLine] {
        var times: [TimeInterval] = []
        var lyricText = rawLine
        var cursor = rawLine.startIndex

        while cursor < rawLine.endIndex, rawLine[cursor] == "[" {
            guard let closing = rawLine[cursor...].firstIndex(of: "]") else { break }
            let tagStart = rawLine.index(after: cursor)
            let value = String(rawLine[tagStart..<closing])
            if let time = parseTimeTag(value) {
                times.append(time)
            }
            cursor = rawLine.index(after: closing)
            lyricText = String(rawLine[cursor...])
        }

        guard !times.isEmpty else { return [] }
        let parsedText = parseLyricText(lyricText, timingOffset: timingOffset)
        let text = parsedText.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let leadingTrim = parsedText.text.prefix { $0.isWhitespace }.count
        let wordTimings = parsedText.wordTimings
            .map { LyricsWordTiming(time: $0.time, characterIndex: max(0, $0.characterIndex - leadingTrim)) }
            .filter { $0.characterIndex <= text.count }
        return times.map { LyricsLine(time: adjustedTime($0, timingOffset: timingOffset), text: text, wordTimings: wordTimings) }
    }

    private func parseTimeTag(_ tag: String) -> TimeInterval? {
        let parts = tag.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let minutes = Double(parts[0]),
              let seconds = Double(parts[1]) else {
            return nil
        }
        return minutes * 60 + seconds
    }

    private func adjustedTime(_ time: TimeInterval, timingOffset: TimeInterval) -> TimeInterval {
        max(0, time - timingOffset)
    }

    private func parseDocumentOffset(in content: String) -> TimeInterval {
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.lowercased().hasPrefix("[offset:"),
                  let closing = line.firstIndex(of: "]") else { continue }
            let valueStart = line.index(line.startIndex, offsetBy: 8)
            let value = line[valueStart..<closing].trimmingCharacters(in: .whitespacesAndNewlines)
            if let milliseconds = Double(value) {
                return milliseconds / 1000
            }
        }
        return 0
    }

    private func parseLyricText(_ text: String, timingOffset: TimeInterval) -> (text: String, wordTimings: [LyricsWordTiming]) {
        var cleaned = ""
        var wordTimings: [LyricsWordTiming] = []
        var index = text.startIndex

        while index < text.endIndex {
            if text[index] == "<",
               let closing = text[index...].firstIndex(of: ">") {
                let tagStart = text.index(after: index)
                let tag = String(text[tagStart..<closing])
                if let time = parseTimeTag(tag) {
                    wordTimings.append(LyricsWordTiming(time: adjustedTime(time, timingOffset: timingOffset), characterIndex: cleaned.count))
                    index = text.index(after: closing)
                    continue
                }
            }
            cleaned.append(text[index])
            index = text.index(after: index)
        }

        return (cleaned, wordTimings)
    }

    private func readText(at url: URL) -> String? {
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        if let text = try? String(contentsOf: url, encoding: .unicode) {
            return text
        }

        let gb18030 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        return try? String(contentsOf: url, encoding: gb18030)
    }

    private func normalize(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: ".", with: "")
    }
}
