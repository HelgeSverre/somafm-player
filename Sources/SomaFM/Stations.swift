import Foundation

struct Station: Decodable, Identifiable {
    let id: String
    let title: String
    let description: String
    let genre: String
    let image: URL?
    let largeimage: URL?
    let lastPlaying: String?
    let playlists: [Playlist]

    var artworkURL: URL? { largeimage ?? image }

    struct Playlist: Decodable {
        let url: URL
        let format: String
        let quality: String
    }

    var playlistURLs: [URL] {
        playlists.filter { $0.url.isSomaFM }.sorted {
            if $0.quality != $1.quality {
                let quality = ["highest": 3, "high": 2, "medium": 1]
                return quality[$0.quality, default: 0] > quality[$1.quality, default: 0]
            }
            return $0.format == "mp3" && $1.format != "mp3"
        }.map(\.url)
    }

    var genres: String {
        genre.split(separator: "|").map {
            switch $0 {
            case "bossanova": "Bossa Nova"
            case "hiphop": "Hip-Hop"
            case "70s": "70s"
            default: $0.capitalized
            }
        }.joined(separator: " · ")
    }

    func matches(_ query: String) -> Bool {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty || [title, genres, description, id].contains {
            $0.localizedStandardContains(term)
        }
    }
}

enum SomaAPI {
    static let catalog = URL(string: "https://api.somafm.com/channels.json")!
    static let userAgent = "SomaFM-Player/1.0 (macOS; personal player)"

    static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    static func stations(from data: Data) throws -> [Station] {
        // A malformed or temporarily unavailable station shouldn't hide the rest.
        struct Entry: Decodable {
            let station: Station?
            init(from decoder: Decoder) {
                station = try? Station(from: decoder)
            }
        }
        struct Feed: Decodable { let channels: [Entry] }

        var ids = Set<String>()
        let stations = try JSONDecoder().decode(Feed.self, from: data).channels.compactMap(\.station).filter {
            !$0.id.isEmpty && !$0.title.isEmpty && !$0.playlistURLs.isEmpty && ids.insert($0.id).inserted
        }
        guard !stations.isEmpty else { throw URLError(.cannotParseResponse) }
        return stations
    }

    static func streams(from data: Data) -> [URL] {
        // PLS FileN entries are ordered mirrors. URLs may themselves contain "=".
        let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline)
        let entries: [(Int, URL)] = lines.compactMap { line in
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            let key = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
            guard key.hasPrefix("file"), let index = Int(key.dropFirst(4)), index > 0,
                  let url = URL(string: parts[1].trimmingCharacters(in: .whitespaces)), url.isSomaFM
            else { return nil }
            return (index, url)
        }
        var seen = Set<URL>()
        return entries.sorted { $0.0 < $1.0 }.map(\.1).filter { seen.insert($0).inserted }
    }
}

private extension URL {
    var isSomaFM: Bool {
        guard scheme == "https", let host = host?.lowercased() else { return false }
        return host == "somafm.com" || host.hasSuffix(".somafm.com")
    }
}
