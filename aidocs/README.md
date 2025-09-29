# Video Quick Look Extension for macOS

A modern Quick Look extension that provides enhanced video preview with technical metadata display.

## Overview

This project implements a macOS 15+ Quick Look extension that displays video files in a split-view interface:
- **Left pane**: Video player with playback controls
- **Right pane**: Technical metadata (codec, FPS, bitrate, resolution, etc.)

## Key Features

- **Broad format support** via VLCKit (libVLC)
- **Hardware-accelerated playback** when available
- **Comprehensive metadata extraction** 
- **Modern Quick Look Preview Extension** (not legacy .qlgenerator)
- **Dark/Light mode support**

## Supported Formats

### Containers
- MP4/MOV, MKV/WebM, AVI
- MPEG-PS/VOB, MPEG-TS/M2TS/MTS
- Ogg/OGM, ASF/WMV

### Video Codecs
- H.264/AVC, H.265/HEVC (8/10-bit)
- AV1 (via dav1d), VP8/VP9
- MPEG-2, MPEG-4 Part 2, ProRes, DV, MJPEG

### Audio Codecs
- AAC/HE-AAC, AC-3/E-AC-3
- DTS/DTS-HD, TrueHD, MP3
- Vorbis, Opus, FLAC, PCM

## Quick Start

1. Build the project in Xcode
2. Install the host app
3. Enable in System Settings → General → Login Items & Extensions → Quick Look
4. Press Space on any video file in Finder

## Architecture

The project consists of two main targets:
1. **Host App**: Contains and registers the Quick Look extension
2. **Quick Look Preview Extension**: Provides the actual preview functionality

## Requirements

- macOS 15+ (Sequoia)
- Apple Silicon (Intel supported via universal builds)
- Xcode 15+