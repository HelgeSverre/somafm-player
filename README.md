<h1 align="center">SomaFM</h1>

<p align="center">
  An unofficial <a href="https://somafm.com/">SomaFM</a> player for the macOS menu bar.
</p>

<p align="center">
  <a href="#run"><img src="https://img.shields.io/badge/macOS-14%2B-24292f?logo=apple&amp;logoColor=white" alt="macOS 14 or later"></a>
  <a href="Package.swift"><img src="https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&amp;logoColor=white" alt="Swift 6.0"></a>
  <a href="Sources/SomaFM/AudioStream.swift"><img src="https://img.shields.io/badge/Audio-AVFoundation-0078D4" alt="Audio powered by AVFoundation"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/player-dark.png">
    <img src="docs/player-light.png" width="390" alt="SomaFM playing Beat Blender, with live track information, volume controls, station artwork, and starred favorites">
  </picture>
</p>

## Run

You’ll need macOS 14 or later and a Swift 6 toolchain with the macOS SDK. The app has no third-party dependencies. Run this command from the repository root.

```sh
./script/build_and_run.sh
```

The script uses Swift Package Manager to build `dist/SomaFM.app`, signs it locally, and launches it. You can also use **Run** in Codex. The app starts silently and stays out of the Dock.

## Listen

Click the waveform in the menu bar and pick a station. The music keeps playing when you close the panel. Check **Now Playing** for the current track or use your Mac’s media keys to pause and resume.

| Action | Control |
| --- | --- |
| Find a station | Search by name, genre, or description. Press **Return** to play the first match. |
| Save a favorite | Click the star next to a station. |
| Show only favorites | Click the star beside the search field. Click it again to show all stations. |
| Mute the player | Click the speaker beside the volume slider. Your Mac’s volume stays the same. |
| Refresh the station list | Press **⌘R** or click the refresh button. |
| Quit | Press **⌘Q** or click **Quit**. |

**Pause** disconnects from the stream. **Play** rejoins the live broadcast.

The app saves your last station, favorites, and volume in macOS preferences under `no.helgesverre.somafm`. To reconnect to your last station after a rebuild, run `./script/build_and_run.sh --resume`.

## How playback works

The player gets station names, artwork, and playlist links from [SomaFM’s channel feed](https://api.somafm.com/channels.json). It prefers the highest-quality MP3 playlist and tries the next playlist if it can’t resolve the `.pls` file.

AVPlayer requests a 20-second buffer and waits for six seconds of playable audio before starting or recovering from a stall. If a server fails or buffering takes 15 seconds, the player tries the next server in the playlist.

## Test

Run the offline tests, including a local stream that delivers silent MP3 audio in uneven bursts.

```sh
swift test
```

The optional live test plays two stations in succession with the player muted.

```sh
SOMAFM_LIVE_TEST=1 swift test
```

---

SomaFM is listener-supported. [Donate directly to SomaFM](https://somafm.com/support/) to help keep the stations on the air.
