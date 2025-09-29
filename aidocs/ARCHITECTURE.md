# Architecture Overview

## Project Structure

```
VideoQuickLook/
├── VideoQuickLook/                 # Host App Target
│   ├── AppDelegate.swift
│   ├── Info.plist
│   └── Resources/
└── VideoQuickLookExtension/        # Quick Look Extension Target
    ├── PreviewViewController.swift  # Main QL controller
    ├── PlayerHostView.swift        # Video player container
    ├── MetadataPane.swift          # Metadata display
    ├── MediaProbe.swift            # Metadata extraction
    ├── CodecMapper.swift           # Codec name mapping
    └── Info.plist
```

## Key Components

### PreviewViewController
- Main entry point for Quick Look
- Implements `QLPreviewingController`
- Manages split view layout
- Coordinates player and metadata loading

### PlayerHostView
- Wraps video player (VLCKit primary, AVKit fallback)
- Handles playback controls
- Manages player state and events

### MetadataPane
- Displays technical information in organized groups
- Handles async metadata population
- Supports skeleton loading states

### MediaProbe
- Extracts metadata using libVLC media tracks
- Fallback to AVFoundation for Apple containers
- Provides structured metadata objects

### CodecMapper
- Maps FourCC codes to human-readable names
- Identifies HDR flags and color spaces
- Handles codec-specific metadata

## Data Flow

1. Quick Look calls `preparePreviewOfFile(at:completionHandler:)`
2. `PlayerHostView` loads media file via VLCKit
3. `MediaProbe` extracts metadata asynchronously 
4. `MetadataPane` renders information in grouped sections
5. Player becomes interactive once loaded

## Dependencies

- **VLCKit**: Primary media engine (LGPL-2.1+)
- **AVFoundation**: Fallback and metadata enhancement
- **AppKit**: UI framework
- **QuickLookUI**: Quick Look integration

## Threading

- Main thread: UI updates and Quick Look callbacks
- Background: Media parsing and metadata extraction
- Async/await pattern for clean async operations