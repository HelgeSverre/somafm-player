import AppKit
import MediaPlayer

/// One set of system media-key handlers for the lifetime of the app.
@MainActor
final class MediaControls {
    private let center = MPNowPlayingInfoCenter.default()

    init(radio: Radio) {
        let commands = MPRemoteCommandCenter.shared()
        commands.togglePlayPauseCommand.addTarget { @Sendable [weak radio] _ in
            Task { @MainActor in radio?.togglePlayback() }
            return .success
        }
        commands.playCommand.addTarget { @Sendable [weak radio] _ in
            Task { @MainActor in
                if radio?.state.active == false { radio?.togglePlayback() }
            }
            return .success
        }
        for command in [commands.pauseCommand, commands.stopCommand] {
            command.addTarget { @Sendable [weak radio] _ in
                Task { @MainActor in radio?.pause() }
                return .success
            }
        }
    }

    func update(station: Station, track: String?, artwork: NSImage?, state: Radio.State) {
        switch state {
        case .idle:
            if center.nowPlayingInfo != nil { center.playbackState = .paused }
        case .failed:
            center.playbackState = .stopped
            center.nowPlayingInfo = nil
        case .connecting, .playing:
            var info: [String: Any] = [
                MPMediaItemPropertyTitle: track ?? station.title,
                MPMediaItemPropertyArtist: track == nil ? "SomaFM" : "SomaFM · \(station.title)",
                MPNowPlayingInfoPropertyIsLiveStream: true,
                MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? 1.0 : 0.0,
            ]
            if let artwork, let data = artwork.tiffRepresentation {
                info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artwork.size) { @Sendable _ in
                    NSImage(data: data) ?? NSImage()
                }
            }
            center.nowPlayingInfo = info
            center.playbackState = state == .playing ? .playing : .interrupted
        }
    }
}
