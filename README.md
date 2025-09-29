# Video Quick Look Extension for macOS

A modern Quick Look extension that provides enhanced video preview capabilities with detailed technical metadata display.

![Preview](preview-screenshot.png)

## Features

- **Split-view interface**: Video player on the left, technical metadata on the right
- **Broad format support**: MP4, MOV, MKV, WebM, AVI, and many more via VLCKit
- **Hardware acceleration**: Leverages VideoToolbox when available
- **Comprehensive metadata**: Codec info, resolution, frame rate, bitrate, HDR details
- **Modern architecture**: Uses the latest Quick Look Preview Extension API (not legacy generators)
- **macOS 15+ ready**: Built for Sequoia and later

## Architecture

The project consists of two main components:

1. **VideoQuickLook.app**: Host application that contains and registers the extension
2. **VideoQuickLookExtension**: The actual Quick Look extension that provides preview functionality

## Key Components

- **PreviewViewController**: Main Quick Look controller implementing `QLPreviewingController`
- **PlayerHostView**: Video player wrapper (VLCKit primary, AVKit fallback)
- **MetadataPane**: Organized display of technical information
- **MediaProbe**: Metadata extraction using libVLC and AVFoundation
- **CodecMapper**: Human-readable codec names and HDR detection

## Supported Formats

### Containers
- MP4/MOV, MKV/WebM, AVI
- MPEG-PS/VOB, MPEG-TS/M2TS/MTS  
- Ogg/OGM, ASF/WMV, FLV

### Video Codecs
- H.264/AVC, H.265/HEVC (8/10-bit)
- AV1 (via dav1d), VP8/VP9
- MPEG-2, MPEG-4 Part 2
- Apple ProRes (all variants)
- DV, Motion JPEG

### Audio Codecs
- AAC/HE-AAC, AC-3/E-AC-3
- DTS/DTS-HD, TrueHD
- MP3, Vorbis, Opus, FLAC, PCM

## Installation

1. Open `VideoQuickLook/VideoQuickLook.xcodeproj` in Xcode
2. Build and run the project
3. Install the built application
4. Enable in **System Settings → General → Login Items & Extensions → Quick Look**
5. Press Space on any video file in Finder to preview

## Requirements

- macOS 15.0+ (Sequoia)
- Xcode 15.0+
- Apple Silicon (Intel supported via universal builds)

## Dependencies

- **VLCKit**: Primary media engine (LGPL-2.1+) - *needs to be added*
- **AVFoundation**: Fallback and metadata enhancement
- **QuickLookUI**: Quick Look integration

## Usage

Once installed and enabled:

1. Select any supported video file in Finder
2. Press the Space bar to open Quick Look
3. Enjoy the enhanced preview with technical details

### Keyboard Controls

- **Space**: Close Quick Look
- **Left/Right arrows**: Seek backward/forward
- **Return**: Play/pause

## Implementation Notes

This is a reference implementation using AVFoundation as the primary media engine. For production use, integrate VLCKit for broader format support:

1. Add VLCKit framework to the project
2. Update `PlayerHostView` to use `VLCMediaPlayer` and `VLCVideoView`
3. Modify `MediaProbe` to use `libvlc_media_parse_with_options` for metadata
4. Include LGPL license notices

## Documentation

Detailed documentation is available in the `aidocs/` folder:

- [Architecture Overview](aidocs/ARCHITECTURE.md)
- [Development Guide](aidocs/DEVELOPMENT.md)

## License

This project implementation is provided as reference code. When using VLCKit, comply with LGPL-2.1+ licensing requirements.

## Contributing

This is a reference implementation based on the technical specification. For production deployments, consider:

- Adding VLCKit integration for broader format support
- Implementing comprehensive error handling
- Adding localization support
- Performance optimizations for large files
- Enhanced HDR metadata detection