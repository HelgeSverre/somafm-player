import SwiftUI

private let coral = Color(red: 0.94, green: 0.27, blue: 0.22)

struct RadioPanel: View {
    @ObservedObject var radio: Radio
    @State private var query = ""
    @State private var favoritesOnly = false
    @FocusState private var searching: Bool

    private var visibleStations: [Station] {
        radio.stations.filter {
            (!favoritesOnly || radio.favorites.contains($0.id)) && $0.matches(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let station = radio.selected {
                PlayerHeader(radio: radio, station: station)
                Divider()
                searchBar
                stationList
            } else if radio.catalogFailed {
                VStack(spacing: 10) {
                    Image(systemName: "antenna.radiowaves.left.and.right.slash")
                        .font(.largeTitle).foregroundStyle(.secondary)
                    Text("Couldn’t load SomaFM stations")
                        .font(.headline)
                    Button("Try Again") { Task { await radio.refresh() } }
                        .disabled(radio.refreshing)
                }.frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ProgressView("Loading stations…")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, minHeight: 180)
            }
            Divider()
            footer
        }
        .frame(width: 354)
        .tint(coral)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search stations", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searching)
                    .onSubmit {
                        if let station = visibleStations.first { radio.play(station) }
                    }
                if !query.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") {
                        query = ""
                        searching = true
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(searching ? coral.opacity(0.7) : .clear))

            Button {
                favoritesOnly.toggle()
            } label: {
                Image(systemName: favoritesOnly ? "star.fill" : "star")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(favoritesOnly ? coral : Color.secondary)
                    .frame(width: 26, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favoritesOnly ? "Show all stations" : "Show favorites")
            .help(favoritesOnly ? "Show all stations" : "Show favorites")
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
    }

    private var stationList: some View {
        let stations = visibleStations
        return ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(stations) { station in
                    StationRow(
                        station: station,
                        selected: radio.selected?.id == station.id,
                        playing: radio.state == .playing,
                        favorite: radio.favorites.contains(station.id),
                        play: {
                            if radio.selected?.id == station.id {
                                radio.togglePlayback()
                            } else {
                                radio.play(station)
                            }
                        },
                        toggleFavorite: { radio.toggleFavorite(station) }
                    )
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
        .frame(height: 312)
        .overlay {
            if stations.isEmpty {
                VStack(spacing: 8) {
                    let emptyFavorites = favoritesOnly && query.isEmpty
                    Image(systemName: emptyFavorites ? "star" : "magnifyingglass")
                        .font(.title)
                    Text(emptyFavorites ? "Star a station to save it here." : "No matching stations")
                    Button("Show all stations") {
                        query = ""
                        favoritesOnly = false
                    }
                    .buttonStyle(.link)
                }
                .foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            if radio.refreshing {
                ProgressView().controlSize(.mini)
            } else {
                Button("Refresh stations", systemImage: "arrow.clockwise") {
                    Task { await radio.refresh() }
                }
                .labelStyle(.iconOnly)
                .keyboardShortcut("r")
                .help("Refresh stations (⌘R)")
            }
            if radio.catalogFailed {
                Text("Couldn’t refresh stations")
            } else if radio.stations.isEmpty {
                Text("SomaFM")
            } else {
                let count = visibleStations.count
                Text(count == 1 ? "1 station" : "\(count) stations")
            }
            Spacer()
            Button {
                NSApp.terminate(nil)
            } label: {
                HStack(spacing: 8) {
                    Text("Quit")
                    Text("⌘Q").foregroundStyle(.tertiary)
                }
            }
            .keyboardShortcut("q")
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .buttonStyle(.plain)
        .padding(.horizontal, 15)
        .frame(height: 36)
    }
}

private struct PlayerHeader: View {
    @ObservedObject var radio: Radio
    let station: Station

    private var subtitle: String {
        switch radio.state {
        case .idle: station.genres
        case .connecting: "Connecting…"
        case .playing: radio.track ?? station.lastPlaying ?? station.genres
        case .failed: "Couldn’t connect. Press play to retry."
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Artwork(image: radio.artwork, size: 76)
                    .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
                    .help(station.description)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .foregroundStyle(coral)
                        Text("SomaFM")
                        if radio.state == .playing {
                            Text("LIVE")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(coral)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(coral.opacity(0.12), in: RoundedRectangle(cornerRadius: 3))
                        }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    Text(station.title)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .help(station.title)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .help(radio.state == .idle ? station.description : subtitle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 76)

                Button(action: radio.togglePlayback) {
                    Image(systemName: radio.state.active ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .offset(x: radio.state.active ? 0 : 1)
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(coral.gradient, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(radio.state.active ? "Pause" : "Play")
                .help(radio.state.active ? "Pause" : "Play")
            }
            HStack(spacing: 9) {
                Button(action: radio.toggleMute) {
                    Image(systemName: radio.volume == 0 ? "speaker.slash.fill" : "speaker.fill")
                        .frame(width: 16)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(radio.volume == 0 ? "Unmute" : "Mute")
                .help(radio.volume == 0 ? "Unmute" : "Mute")
                Slider(value: $radio.volume, in: 0...1)
                    .controlSize(.small)
                    .accessibilityLabel("Volume")
                Image(systemName: "speaker.wave.3.fill")
                    .accessibilityHidden(true)
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }
}

private struct StationRow: View {
    let station: Station
    let selected: Bool
    let playing: Bool
    let favorite: Bool
    let play: () -> Void
    let toggleFavorite: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: play) {
                HStack(spacing: 10) {
                    Artwork(url: station.image ?? station.largeimage, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(station.title).font(.system(size: 13, weight: .medium))
                        Text(station.genres).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    if selected && playing {
                        Image(systemName: "waveform").foregroundStyle(coral)
                    }
                }
                .frame(height: 50)
                .contentShape(Rectangle())
            }
            .help(station.description)
            .accessibilityAddTraits(selected ? .isSelected : [])
            Button(action: toggleFavorite) {
                Image(systemName: favorite ? "star.fill" : "star")
                    .foregroundStyle(favorite ? coral : Color.secondary)
                    .frame(width: 26, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(favorite ? "Remove \(station.title) from favorites" : "Favorite \(station.title)")
            .opacity(favorite || hovering ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 7)
        .background(
            selected ? coral.opacity(0.12) : Color.primary.opacity(hovering ? 0.07 : 0),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

private struct Artwork: View {
    var url: URL?
    var image: NSImage?
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.15, style: .continuous)
        AsyncImage(url: url) { phase in
            if let image = image.map(Image.init(nsImage:)) ?? phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    Color.primary.opacity(0.07)
                    Image(systemName: "radio").foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.primary.opacity(0.10), lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}
