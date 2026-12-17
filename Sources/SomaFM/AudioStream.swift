import AVFoundation
import Combine

/// Owns the observers for a single Icecast connection.
@MainActor
final class AudioStream: NSObject, @preconcurrency AVPlayerItemMetadataOutputPushDelegate {
    enum Event {
        case playing, buffering, ended
        case title(String)
    }

    private let player: AVPlayer
    private var playing = false
    private var bufferObservation: AnyCancellable?
    private var observations = Set<AnyCancellable>()
    private var timeout: Task<Void, Never>?
    private var onEvent: ((Event) -> Void)?

    var volume: Float {
        get { player.volume }
        set { player.volume = newValue }
    }

    init(url: URL, volume: Float, onEvent: @escaping (Event) -> Void) {
        let asset = AVURLAsset(url: url, options: [AVURLAssetHTTPUserAgentKey: SomaAPI.userAgent])
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 20
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = true
        player = AVPlayer(playerItem: item)
        self.onEvent = onEvent
        super.init()

        player.volume = volume
        let metadata = AVPlayerItemMetadataOutput(identifiers: nil)
        metadata.setDelegate(self, queue: .main)
        item.add(metadata)

        player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                switch status {
                case .playing:
                    timeout?.cancel()
                    playing = true
                    self.onEvent?(.playing)
                case .waitingToPlayAtSpecifiedRate where playing:
                    waitForAudio()
                default:
                    break
                }
            }.store(in: &observations)

        item.publisher(for: \.status)
            .filter { $0 == .failed }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.onEvent?(.ended) }
            .store(in: &observations)

        for name in [AVPlayerItem.didPlayToEndTimeNotification, AVPlayerItem.failedToPlayToEndTimeNotification] {
            NotificationCenter.default.publisher(for: name, object: item)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.onEvent?(.ended) }
                .store(in: &observations)
        }

        waitForAudio()
    }

    func stop() {
        onEvent = nil
        timeout?.cancel()
        bufferObservation = nil
        observations.removeAll()
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    private func waitForAudio() {
        guard let item = player.currentItem else { return }
        playing = false
        player.pause()
        onEvent?(.buffering)
        // The preferred duration is only a hint. Icecast delivers bursts, so
        // wait for real audio ahead of the playhead on startup and after a stall.
        let position = player.currentTime().seconds
        let start = position.isFinite ? position : 0
        bufferObservation = item.publisher(for: \.loadedTimeRanges)
            .first { ranges in
                ranges.contains {
                    let range = $0.timeRangeValue
                    return range.start.seconds <= start + 0.1 && range.end.seconds - start >= 6
                }
            }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.player.play() }

        timeout?.cancel()
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            self?.onEvent?(.ended)
        }
    }

    func metadataOutput(
        _ output: AVPlayerItemMetadataOutput,
        didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup],
        from track: AVPlayerItemTrack?
    ) {
        let items = groups.flatMap(\.items)
        guard let item = items.first(where: { $0.identifier == .icyMetadataStreamTitle }) else { return }
        Task { [weak self] in
            guard let title = try? await item.load(.stringValue), !title.isEmpty else { return }
            self?.onEvent?(.title(title))
        }
    }
}
