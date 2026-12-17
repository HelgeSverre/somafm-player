import Foundation
import Testing
@testable import SomaFM

private let feed = Data("""
{
  "channels": [
    { "id": "bad" },
    {
      "id": "groovesalad", "title": "Groove Salad",
      "genre": "ambient|electronic", "description": "Chilled downtempo beats",
      "playlists": [
        {"url": "https://api.somafm.com/low.pls", "format":"mp3", "quality":"low"},
        {"url": "https://api.somafm.com/aac.pls", "format":"aac", "quality":"highest"},
        {"url": "https://api.somafm.com/high.pls", "format":"mp3", "quality":"highest"}
      ]
    },
    {
      "id": "groovesalad", "title": "Duplicate",
      "genre": "ambient", "description": "Duplicate",
      "playlists": [{"url":"https://somafm.com/test.pls", "format":"mp3", "quality":"highest"}]
    },
    { "id": "offline", "title": "Offline", "genre": "live", "description": "", "playlists": [] }
  ]
}
""".utf8)

@Test func catalogAndSearch() throws {
    let stations = try SomaAPI.stations(from: feed)
    #expect(stations.count == 1)
    let station = try #require(stations.first)
    #expect(station.title == "Groove Salad")
    #expect(station.genres == "Ambient · Electronic")
    #expect(station.matches("  GrOOve "))
    #expect(station.matches("AMBIENT"))
    #expect(station.matches("downtempo"))
    #expect(!station.matches("reggae"))
    #expect(station.playlistURLs.map(\.lastPathComponent) == ["high.pls", "aac.pls", "low.pls"])
    #expect(throws: URLError.self) { try SomaAPI.stations(from: Data(#"{"channels":[]}"#.utf8)) }
}

@Test func parsesPLSMirrors() {
    let lines = [
        "[playlist]", "numberofentries=3",
        "File10=https://ice4.somafm.com/stream",
        "Title1=SomaFM: Groove Salad",
        " file2 = https://ice2.somafm.com/stream?example=1 ",
        "File1=https://ice5.somafm.com/stream",
        "File3=https://ice5.somafm.com/stream",
        "File4=http://ice4.somafm.com/stream",
        "File5=https://notsomafm.com/stream",
        "File6=file:///etc/hosts",
        "FileBad=https://ice2.somafm.com/stream",
        "Length1=-1", "Version=2"
    ]
    let urls = SomaAPI.streams(from: Data(lines.joined(separator: "\r\n").utf8))
    #expect(urls.map(\.absoluteString) == [
        "https://ice5.somafm.com/stream",
        "https://ice2.somafm.com/stream?example=1",
        "https://ice4.somafm.com/stream",
    ])
    #expect(SomaAPI.streams(from: Data("<html>Unavailable</html>".utf8)).isEmpty)
}

@MainActor
@Test func preferencesAndCancellation() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let radio = Radio(defaults: defaults)
    let station = try #require(SomaAPI.stations(from: feed).first)
    radio.volume = 0.25
    radio.toggleMute()
    #expect(radio.volume == 0)
    radio.toggleMute()
    radio.toggleFavorite(station)
    radio.play(station)
    radio.togglePlayback()
    await Task.yield()
    #expect(radio.state == .idle)
    #expect(defaults.string(forKey: "station") == station.id)
    let restored = Radio(defaults: defaults)
    #expect(restored.volume == 0.25)
    #expect(restored.favorites == [station.id])
    restored.toggleFavorite(station)
    #expect(restored.favorites.isEmpty)
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["SOMAFM_LIVE_TEST"] == "1"))
func livePlayback() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    let radio = Radio(defaults: defaults)
    defer {
        radio.pause()
        defaults.removePersistentDomain(forName: suite)
    }
    radio.volume = 0
    await radio.refresh()
    let station = try #require(radio.selected)
    print("Loaded \(radio.stations.count) stations")
    radio.play(station)
    for _ in 0..<80 {
        if radio.state == .playing && radio.track != nil || radio.state == .failed { break }
        try await Task.sleep(for: .milliseconds(250))
    }
    print("AVPlayer state \(radio.state), ICY title \(radio.track ?? "unavailable")")
    try #require(radio.state == .playing)
    radio.pause()
    #expect(radio.state == .idle)
    #expect(radio.track == nil)
    radio.togglePlayback()
    let other = try #require(radio.stations.first { $0.id != station.id })
    radio.play(other)
    for _ in 0..<60 where radio.state == .connecting {
        try await Task.sleep(for: .milliseconds(250))
    }
    #expect(radio.selected?.id == other.id)
    #expect(radio.state == .playing)
}
