import Testing
import Foundation
@testable import RadioCore

private func url(_ s: String) -> URL { URL(string: s)! }
private let secure = url("https://example.org/live")

@Test func pastedLinkTrimsAndAddsScheme() {
    #expect(pastedLink("  https://kexp.streamguys1.com/kexp160.aac\n") == url("https://kexp.streamguys1.com/kexp160.aac"))
    #expect(pastedLink("kexp.streamguys1.com/kexp160.aac") == url("https://kexp.streamguys1.com/kexp160.aac"))
    #expect(pastedLink("not a link") == nil)
    #expect(pastedLink("") == nil)
    #expect(pastedLink("ftp://x.org/a") == nil)
    #expect(pastedLink("https://a.org/1\nhttps://b.org/2") == url("https://a.org/1"))
}

@Test func kinds() {
    #expect(linkKind(status: 200, contentType: "audio/aac", finalURL: secure) == .stream(format: "AAC"))
    #expect(linkKind(status: 200, contentType: "audio/aacp", finalURL: secure) == .stream(format: "AAC"))
    #expect(linkKind(status: 200, contentType: "audio/mpeg; charset=x", finalURL: secure) == .stream(format: "MP3"))
    #expect(linkKind(status: 200, contentType: "Audio/MPEG", finalURL: secure) == .stream(format: "MP3"))
    #expect(linkKind(status: 200, contentType: "application/vnd.apple.mpegurl", finalURL: secure) == .stream(format: "HLS"))
    #expect(linkKind(status: 200, contentType: "application/x-mpegurl", finalURL: secure) == .stream(format: "HLS"))
    #expect(linkKind(status: 200, contentType: "application/vnd.apple.mpegurl", finalURL: url("https://example.org/live.m3u8")) == .stream(format: "HLS"))
    #expect(linkKind(status: 200, contentType: "text/html; charset=utf-8", finalURL: url("https://www.kexp.org/")) == .webPage)
    #expect(linkKind(status: 200, contentType: "audio/x-scpls", finalURL: url("https://example.org/live.pls")) == .playlist)
    #expect(linkKind(status: 200, contentType: "text/plain", finalURL: url("https://example.org/live.m3u")) == .playlist)
    #expect(linkKind(status: 200, contentType: "audio/x-mpegurl", finalURL: secure) == .playlist)
    #expect(linkKind(status: 200, contentType: "audio/mpegurl", finalURL: secure) == .playlist)
    #expect(linkKind(status: 200, contentType: "audio/mpeg", finalURL: url("http://example.org/live")) == .insecure)
    #expect(linkKind(status: 404, contentType: "audio/mpeg", finalURL: secure) == .unplayable)
    #expect(linkKind(status: 200, contentType: nil, finalURL: secure) == .unplayable)
    #expect(linkKind(status: 200, contentType: "image/png", finalURL: secure) == .unplayable)
}

@Test func readsPLS() {
    let text = "[playlist]\nFile2=https://b.org/2\nFile1=https://a.org/1\nTitle1=x\nNumberOfEntries=2\n"
    #expect(playlistEntries(text) == [url("https://a.org/1"), url("https://b.org/2")])
}

@Test func readsM3U() {
    let text = "#EXTM3U\n#EXTINF:-1,KEXP\nhttps://a.org/1\n\nhttp://b.org/2\nfile:///etc/passwd\n"
    #expect(playlistEntries(text) == [url("https://a.org/1"), url("http://b.org/2")])
}

@Test func playlistCapsAtTen() {
    let text = (1...15).map { "https://a.org/\($0)" }.joined(separator: "\n")
    #expect(playlistEntries(text).count == 10)
}

@Test func bitrate() {
    #expect(RadioCore.bitrate(icyBR: "160") == 160)
    #expect(RadioCore.bitrate(icyBR: "160,128") == 160)
    #expect(RadioCore.bitrate(icyBR: nil) == nil)
    #expect(RadioCore.bitrate(icyBR: "x") == nil)
    #expect(RadioCore.bitrate(icyBR: "0") == nil)
}

@Test func playlistTextIsUTF8() {
    let text = playlistText(Data("[playlist]\nFile1=https://a.example/é\n".utf8))
    #expect(text == "[playlist]\nFile1=https://a.example/é\n")
}

@Test func playlistTextFallsBackToLatin1() {
    let data = Data([0x23, 0x20, 0xE9, 0x0A]) + Data("https://a.example/live\n".utf8)   // "# é" in Latin-1
    #expect(playlistText(data) == "# é\nhttps://a.example/live\n")
    #expect(playlistEntries(playlistText(data)) == [URL(string: "https://a.example/live")!])
}

@Test func playlistTextDropsTheByteOrderMark() {
    let data = Data([0xEF, 0xBB, 0xBF]) + Data("https://a.example/live\n".utf8)
    #expect(playlistText(data) == "https://a.example/live\n")
    #expect(playlistEntries(playlistText(data)) == [URL(string: "https://a.example/live")!])
}

@Test func playlistTextReadsAtMost64KB() {
    let entry = Data("https://a.example/live\n".utf8)
    let data = entry + Data(repeating: 0x23, count: playlistByteLimit) + Data("\nhttps://b.example/late\n".utf8)
    let text = playlistText(data)
    #expect(text.utf8.count == playlistByteLimit)
    #expect(playlistEntries(text) == [URL(string: "https://a.example/live")!])
}

@Test func hlsMasterPlaylistIsHLS() {
    let text = "#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-STREAM-INF:BANDWIDTH=128000,CODECS=\"mp4a.40.2\"\nchunklist_128.m3u8\n"
    #expect(isHLS(text))
}

@Test func hlsMediaPlaylistIsHLS() {
    let text = "#EXTM3U\n#EXT-X-TARGETDURATION:10\n#EXT-X-MEDIA-SEQUENCE:1\n#EXTINF:10.0,\nhttps://a.example/seg1.aac\n"
    #expect(isHLS(text))
}

@Test func plainM3UIsNotHLS() {
    #expect(!isHLS("#EXTM3U\n#EXTINF:-1,KEXP\nhttps://a.org/1\nhttp://b.org/2\n"))
    #expect(!isHLS("https://a.org/1\nhttps://b.org/2\n"))
    #expect(!isHLS("[playlist]\nFile1=https://a.org/1\nNumberOfEntries=1\n"))
}

@Test func emptyTextIsNotHLS() {
    #expect(!isHLS(""))
}
