import Foundation
import os
import RadioCore

/// What a pasted link turned out to be.
enum LinkResult: Equatable, Sendable {
    /// A stream that answers over https: the address to keep, its format ("MP3", "AAC", "HLS"),
    /// its bitrate if it says, and the station it names itself as, if it does. The address is the
    /// link as the station publishes it (for a playlist, its entry as listed), not where its
    /// redirects ended: those can be an edge server or carry a session token. The player follows
    /// the redirects itself.
    case plays(stream: URL, format: String, kbps: Int?, named: NamedStation?)
    case webPage, insecure, noAnswer, unplayable
}

/// What the FCC says about a call sign, for a stream.
enum LookupResult: Equatable, Sendable {
    case found(Station)
    /// The FCC answered, with no licensed FM station for the call sign.
    case notFM
    /// The FCC did not answer, or not with its list.
    case noAnswer
}

/// Checks a pasted link and looks its station up with the FCC. Its requests go only to the link,
/// a playlist's entries and the FCC: no cookies, no cache, nothing about the person. The log
/// carries a link's host and what it turned out to be, never its path or query.
actor LinkChecker {
    /// How long a link has to answer.
    static let timeout: TimeInterval = 8

    private let session: URLSession
    private let log = Logger(subsystem: "HingeRadio", category: "add")

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Self.timeout
        configuration.timeoutIntervalForResource = Self.timeout
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpAdditionalHeaders = ["User-Agent": "HingeRadio/1.0"]
        session = URLSession(configuration: configuration, delegate: HTTPSRedirectsOnly(), delegateQueue: nil)
    }

    deinit { session.invalidateAndCancel() }

    /// Whether `url` plays: a stream over https after any redirects, or a playlist whose first
    /// entry that plays is the stream.
    func check(_ url: URL) async -> LinkResult {
        let result: LinkResult
        switch await probe(url) {
        case let .answered(kind, _, response, body):
            switch kind {
            case .playlist:
                result = await checkPlaylist(await readAll(body), from: url, response: response)
            case let .stream(format):
                result = .plays(stream: url, format: format,
                                kbps: bitrate(icyBR: response?.value(forHTTPHeaderField: "icy-br")),
                                named: icyStation(response?.value(forHTTPHeaderField: "icy-name")))
            case .webPage: result = .webPage
            case .insecure: result = .insecure
            case .unplayable: result = .unplayable
            }
            body?.task.cancel()
        case .noAnswer:
            result = .noAnswer
        }
        log.notice("CHECK \(Self.host(url), privacy: .public) \(Self.describe(result), privacy: .public)")
        return result
    }

    /// The FCC's licensed FM station for `callSign`, playing from `stream`. `callSign` is already
    /// a call sign (`typedCallSign`, `icyStation`): nothing else goes to the FCC.
    func lookUp(callSign: String, stream: URL) async -> LookupResult {
        var request = URLRequest(url: fccCallURL(callSign))
        request.timeoutInterval = Self.timeout
        let result: LookupResult
        var status = 0
        do {
            let (data, response) = try await session.data(for: request)
            status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status != 200 {
                result = .noAnswer
            } else {
                let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
                let lookup = fccLookup(text, callSign: callSign)
                switch lookup {
                case .found: result = station(lookup, stream: stream).map(LookupResult.found) ?? .noAnswer
                case .notFM: result = .notFM
                case .unreadable: result = .noAnswer
                }
            }
        } catch {
            result = .noAnswer
        }
        log.notice("LOOKUP \(callSign, privacy: .public) HTTP \(status) \(Self.describe(result), privacy: .public)")
        return result
    }

    // MARK: - Private

    private enum Probe {
        /// The link answered: what it is, the address it ended at, its headers, and its body
        /// (open; the caller reads or cancels it).
        case answered(LinkKind, URL, HTTPURLResponse?, URLSession.AsyncBytes?)
        case noAnswer
    }

    /// Requests `url` and reads its headers and, for a stream, its first byte. Plain http is not
    /// requested (iOS refuses it, and so does `linkKind`); a redirect to plain http is not
    /// followed, and counts as insecure.
    private func probe(_ url: URL) async -> Probe {
        guard url.scheme?.lowercased() == "https" else {
            return .answered(linkKind(status: 0, contentType: nil, finalURL: url), url, nil, nil)
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = Self.timeout
        request.setValue("1", forHTTPHeaderField: "Icy-MetaData")
        do {
            let (bytes, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                bytes.task.cancel()
                return .answered(.unplayable, url, nil, nil)
            }
            let final = http.url ?? url
            if (300..<400).contains(http.statusCode),
               let location = http.value(forHTTPHeaderField: "Location"),
               let next = URL(string: location, relativeTo: final), next.scheme?.lowercased() == "http" {
                bytes.task.cancel()
                return .answered(.insecure, next, http, nil)
            }
            let kind = linkKind(status: http.statusCode, contentType: http.mimeType ?? http.value(forHTTPHeaderField: "Content-Type"),
                                finalURL: final)
            if case .stream = kind {
                // A stream that sends its headers but no sound is not playing.
                var iterator = bytes.makeAsyncIterator()
                guard try await iterator.next() != nil else {
                    bytes.task.cancel()
                    return .answered(.unplayable, final, http, nil)
                }
            }
            return .answered(kind, final, http, bytes)
        } catch {
            return .noAnswer
        }
    }

    /// Up to `playlistByteLimit` bytes of a playlist's body.
    private func readAll(_ body: URLSession.AsyncBytes?) async -> Data {
        guard let body else { return Data() }
        var data = Data()
        do {
            for try await byte in body {
                data.append(byte)
                if data.count >= playlistByteLimit { break }
            }
        } catch {}
        body.task.cancel()
        return data
    }

    /// The first entry of a playlist that plays as a stream, tried in order. An entry that is
    /// itself a playlist counts as unplayable: one level only. A playlist that is HLS, sent as
    /// `audio/mpegurl` or `audio/x-mpegurl`, is the stream: `url` plays as it is.
    private func checkPlaylist(_ data: Data, from url: URL, response: HTTPURLResponse?) async -> LinkResult {
        let text = playlistText(data)
        if isHLS(text) {
            return .plays(stream: url, format: "HLS",
                          kbps: bitrate(icyBR: response?.value(forHTTPHeaderField: "icy-br")),
                          named: icyStation(response?.value(forHTTPHeaderField: "icy-name")))
        }
        let entries = playlistEntries(text)
        guard !entries.isEmpty else { return .unplayable }
        var results: [LinkResult] = []
        for entry in entries {
            let result: LinkResult
            switch await probe(entry) {
            case let .answered(kind, _, response, body):
                body?.task.cancel()
                switch kind {
                case let .stream(format):
                    return .plays(stream: entry, format: format,
                                  kbps: bitrate(icyBR: response?.value(forHTTPHeaderField: "icy-br")),
                                  named: icyStation(response?.value(forHTTPHeaderField: "icy-name")))
                case .insecure: result = .insecure
                case .webPage, .playlist, .unplayable: result = .unplayable
                }
            case .noAnswer:
                result = .noAnswer
            }
            results.append(result)
        }
        if results.allSatisfy({ $0 == .insecure }) { return .insecure }
        if results.contains(.noAnswer), !results.contains(.unplayable) { return .noAnswer }
        return .unplayable
    }

    /// A link's host, for the log: never its path or query.
    private static func host(_ url: URL) -> String { url.host() ?? "?" }

    private static func describe(_ result: LinkResult) -> String {
        switch result {
        case let .plays(stream, format, kbps, named):
            "plays \(format) \(kbps.map { "\($0) kbps" } ?? "no bitrate") from \(host(stream)) named \(named.map { "\($0.callSign) \($0.frequency.map { String($0) } ?? "-")" } ?? "nothing")"
        case .webPage: "webPage"
        case .insecure: "insecure"
        case .noAnswer: "noAnswer"
        case .unplayable: "unplayable"
        }
    }

    private static func describe(_ result: LookupResult) -> String {
        switch result {
        case let .found(station): "found \(station.callSign) \(station.frequency) \(station.licenceCity)"
        case .notFM: "notFM"
        case .noAnswer: "noAnswer"
        }
    }
}

/// Follows a redirect only to https. A redirect elsewhere is not followed: its response comes
/// back as it is, and `LinkChecker` reads its `Location`.
private final class HTTPSRedirectsOnly: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        request.url?.scheme?.lowercased() == "https" ? request : nil
    }
}
