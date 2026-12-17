import AppKit

@MainActor
final class Radio: ObservableObject {
    enum State {
        case idle, connecting, playing, failed
        var active: Bool { self == .playing || self == .connecting }
    }

    @Published private(set) var stations: [Station] = []
    @Published private(set) var selected: Station? {
        didSet {
            if selected?.artworkURL != oldValue?.artworkURL { loadArtwork() }
        }
    }
    @Published private(set) var artwork: NSImage?
    @Published private(set) var refreshing = false
    @Published private(set) var catalogFailed = false
    @Published private(set) var state = State.idle {
        didSet { updateNowPlaying() }
    }
    @Published private(set) var track: String? {
        didSet { updateNowPlaying() }
    }
    @Published private(set) var favorites: Set<String> {
        didSet { defaults.set(Array(favorites), forKey: "favorites") }
    }
    @Published var volume: Float {
        didSet {
            stream?.volume = volume
            defaults.set(volume, forKey: "volume")
        }
    }

    private let defaults: UserDefaults
    private var resolution: Task<Void, Never>?
    private var loadingArtwork: Task<Void, Never>?
    private var stream: AudioStream?
    private var mirrors: [URL] = []
    private var previousVolume: Float = 0.6
    private var mediaControls: MediaControls?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        volume = defaults.object(forKey: "volume") as? Float ?? 0.6
        favorites = Set(defaults.stringArray(forKey: "favorites") ?? [])
    }

    func prepare() async {
        if mediaControls == nil { mediaControls = MediaControls(radio: self) }
        if stations.isEmpty { await refresh() }
    }

    // Share the full-size image between the panel and macOS Now Playing.
    private func loadArtwork() {
        loadingArtwork?.cancel()
        artwork = nil
        guard let url = selected?.artworkURL else { return }
        loadingArtwork = Task { [weak self] in
            guard let data = try? await SomaAPI.fetch(url), !Task.isCancelled else { return }
            self?.artwork = NSImage(data: data)
            self?.updateNowPlaying()
        }
    }

    func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        do {
            let data = try await SomaAPI.fetch(SomaAPI.catalog)
            stations = try SomaAPI.stations(from: data)
            catalogFailed = false
            let id = selected?.id ?? defaults.string(forKey: "station") ?? "groovesalad"
            selected = stations.first { $0.id == id } ?? (state.active ? selected : stations.first)
        } catch {
            if !Task.isCancelled { catalogFailed = true }
        }
    }

    func toggleFavorite(_ station: Station) {
        if !favorites.insert(station.id).inserted { favorites.remove(station.id) }
    }

    func toggleMute() {
        if volume > 0 {
            previousVolume = volume
            volume = 0
        } else {
            volume = previousVolume
        }
    }

    func togglePlayback() {
        if state.active {
            pause()
        } else if let selected {
            play(selected)
        }
    }

    func pause() {
        // Disconnect while paused so the next play joins the live broadcast.
        resolution?.cancel()
        stream?.stop()
        stream = nil
        mirrors.removeAll()
        state = .idle
        track = nil
    }

    func play(_ station: Station) {
        pause()
        selected = station
        defaults.set(station.id, forKey: "station")
        state = .connecting
        resolution = Task { [weak self] in
            for url in station.playlistURLs {
                if Task.isCancelled { return }
                guard let data = try? await SomaAPI.fetch(url) else { continue }
                let servers = SomaAPI.streams(from: data)
                if !servers.isEmpty {
                    guard !Task.isCancelled else { return }
                    self?.mirrors = servers
                    break
                }
            }
            guard !Task.isCancelled else { return }
            self?.connectNext()
        }
    }

    private func connectNext() {
        stream?.stop()
        stream = nil
        guard !mirrors.isEmpty else {
            state = .failed
            return
        }
        stream = AudioStream(url: mirrors.removeFirst(), volume: volume) { [weak self] event in
            guard let self else { return }
            switch event {
            case .playing: state = .playing
            case .buffering: state = .connecting
            case .title(let title): track = title
            case .ended: connectNext()
            }
        }
    }

    private func updateNowPlaying() {
        guard let selected else { return }
        mediaControls?.update(station: selected, track: track, artwork: artwork, state: state)
    }
}
