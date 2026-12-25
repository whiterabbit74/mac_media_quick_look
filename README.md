<p align="center">
  <img src="docs/icon.svg" width="128" alt="Video Quick Look icon">
</p>

<h1 align="center">Video Quick Look</h1>

<p align="center">Press Space on an MKV or WebM file in Finder and watch it, with the technical details alongside.</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-6a5cff" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/Swift-6-ff8a1f" alt="Swift 6">
  <img src="https://img.shields.io/badge/dependencies-none-2b1fb8" alt="No dependencies">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-555" alt="MIT license"></a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/preview-dark.png">
  <img src="docs/preview-light.png" alt="Quick Look playing an MKV file, with codec, audio, subtitle and file details on the right">
</picture>

Finder shows only an icon for Matroska and WebM files. This Quick Look extension plays them and lists the codec, resolution, frame rate, bit depth, HDR format, audio tracks, subtitles and bitrate.

It does not bundle FFmpeg or VLC. A small Swift demuxer reads the container, and the decoders already in macOS do the rest.

## Supported formats

| Files | Video | Audio |
| --- | --- | --- |
| `.mkv`, `.webm` | H.264, HEVC, VP9, AV1¹ | AAC, AC-3, E-AC-3, MP3, Opus, FLAC |
| `.m4v`, `.ts`, `.mts` | Whatever macOS plays | Whatever macOS plays |

¹ On Macs with a hardware AV1 decoder (M3 and later).

- **Unsupported video**, such as VP8 or MPEG-2 in an MKV, still gets the full details pane.
- **Unsupported audio**, such as DTS, TrueHD or Vorbis, plays silently unless the file has another track that macOS can decode.
- **Subtitles** are listed but not drawn.
- **`.mp4` and `.mov`** always open in Apple's own preview. macOS does not let extensions replace it.

## Install

1. Download [VideoQuickLook.dmg](https://github.com/whiterabbit74/mac_media_quick_look/releases/latest/download/VideoQuickLook.dmg). It needs macOS 15 or later, on Apple silicon or Intel.
2. Drag the app to **Applications** and open it. macOS blocks the first launch because this build is signed but not yet notarized by Apple. Go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. Select an `.mkv` in Finder and press Space.

If you still see only an icon, turn the extension on in **System Settings → General → Login Items & Extensions → Quick Look**.

To uninstall, delete `/Applications/VideoQuickLook.app`.

## How it works

| File | Role |
| --- | --- |
| [`Matroska.swift`](Extension/Matroska.swift) | Reads tracks, the seek index and packets from a memory-mapped file |
| [`SampleFormat.swift`](Extension/SampleFormat.swift) | Describes each track to VideoToolbox and Core Audio |
| [`MatroskaPlayer.swift`](Extension/MatroskaPlayer.swift) | Feeds packets to the system renderers and keeps audio and video in sync |
| [`MediaInfo.swift`](Extension/MediaInfo.swift) | Collects the values for the details pane |
| [`PreviewViewController.swift`](Extension/PreviewViewController.swift) | The Quick Look entry point |

## Development

You need Xcode 16 or later.

```bash
git clone https://github.com/whiterabbit74/mac_media_quick_look.git
cd mac_media_quick_look
./build.sh install   # build and copy to /Applications
./build.sh           # build only, to build/VideoQuickLook.app
./build.sh test      # unit tests, including 20,000 randomly damaged files
```

The Xcode project is generated from `project.yml`. After changing that file, install [XcodeGen](https://github.com/yonaskolb/XcodeGen) and run the script again. Set `SIGN_IDENTITY` and `TEAM_ID` to sign with your own certificate.

## License

[MIT](LICENSE)
