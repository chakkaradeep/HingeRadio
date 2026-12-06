import Foundation

/// The address in pasted text: trimmed, first line only, `https://` added when the
/// text looks like a host. Nil for anything without an http(s) host.
public func pastedLink(_ text: String) -> URL? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let line = trimmed.split(whereSeparator: \.isNewline).first
            .map({ String($0).trimmingCharacters(in: .whitespaces) }),
          !line.isEmpty, !line.contains(" ") else { return nil }
    var candidate = line
    if !line.contains("://") {
        let token = line.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
        guard token.contains(".") else { return nil }
        candidate = "https://" + line
    }
    guard let url = URL(string: candidate),
          let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
          let host = url.host, !host.isEmpty else { return nil }
    return url
}

public enum LinkKind: Equatable, Sendable {
    case stream(format: String), playlist, webPage, insecure, unplayable
}

private let streamFormats: [String: String] = [
    "audio/mpeg": "MP3",
    "audio/aac": "AAC",
    "audio/aacp": "AAC",
    "application/vnd.apple.mpegurl": "HLS",
    "application/x-mpegurl": "HLS",
]
private let playlistTypes: Set<String> = ["audio/x-scpls", "audio/x-mpegurl", "audio/mpegurl"]

/// What a link turned out to be, from its final status, content type and address.
public func linkKind(status: Int, contentType: String?, finalURL: URL) -> LinkKind {
    if finalURL.scheme?.lowercased() != "https" { return .insecure }
    guard status == 200 else { return .unplayable }
    let ext = finalURL.pathExtension.lowercased()
    let type = contentType?.split(separator: ";").first
        .map { $0.trimmingCharacters(in: .whitespaces).lowercased() } ?? ""
    if ext == "pls" || ext == "m3u" || playlistTypes.contains(type) { return .playlist }
    if let format = streamFormats[type] { return .stream(format: format) }
    if type == "text/html" { return .webPage }
    return .unplayable
}

/// The addresses in a `.pls` or `.m3u` playlist: http and https only, in order, at most 10.
public func playlistEntries(_ text: String) -> [URL] {
    let lines = text.split(whereSeparator: \.isNewline)
        .map { $0.trimmingCharacters(in: .whitespaces) }
    var candidates: [String]
    if lines.contains(where: { $0.lowercased() == "[playlist]" }) {
        let numbered: [(Int, String)] = lines.compactMap { line in
            guard line.lowercased().hasPrefix("file"), let eq = line.firstIndex(of: "="),
                  let n = Int(line[line.index(line.startIndex, offsetBy: 4)..<eq]
                    .trimmingCharacters(in: .whitespaces)) else { return nil }
            return (n, line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces))
        }
        candidates = numbered.sorted { $0.0 < $1.0 }.map(\.1)
    } else {
        candidates = lines.filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }
    let urls = candidates.compactMap { s -> URL? in
        guard let url = URL(string: s), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", url.host?.isEmpty == false else { return nil }
        return url
    }
    return Array(urls.prefix(10))
}

/// Whether a playlist's text is an HLS stream rather than a list of links: a line with an
/// `#EXT-X-` tag (`#EXT-X-STREAM-INF`, `#EXT-X-TARGETDURATION`). Some servers send HLS as
/// `audio/mpegurl` or `audio/x-mpegurl`, the types of a plain `.m3u`.
public func isHLS(_ text: String) -> Bool {
    text.split(whereSeparator: \.isNewline)
        .contains { $0.trimmingCharacters(in: .whitespaces).uppercased().hasPrefix("#EXT-X-") }
}

/// The first number in an `icy-br` header ("160" or "160,128"); positive values only.
public func bitrate(icyBR: String?) -> Int? {
    guard let first = icyBR?.split(separator: ",").first,
          let n = Int(first.trimmingCharacters(in: .whitespaces)), n > 0 else { return nil }
    return n
}

/// The most of a playlist file that is read.
public let playlistByteLimit = 64 * 1024

/// A playlist file's text: its first `playlistByteLimit` bytes, as UTF-8 or else Latin-1, without
/// a leading byte-order mark.
public func playlistText(_ data: Data) -> String {
    let head = data.prefix(playlistByteLimit)
    var text = String(data: head, encoding: .utf8) ?? String(data: head, encoding: .isoLatin1) ?? ""
    if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
    return text
}
