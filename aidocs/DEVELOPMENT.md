# Development Guide

## Setup

1. **Clone and open project**
   ```bash
   git clone <repository-url>
   cd mac_media_quick_look
   open VideoQuickLook.xcodeproj
   ```

2. **Install VLCKit dependency**
   - Add VLCKit as a framework dependency
   - Ensure dynamic linking and proper code signing
   - Include LGPL license notices in Credits.rtf

3. **Configure signing**
   - Set up development team and bundle identifiers
   - Sign both host app and extension targets
   - Enable App Sandbox with appropriate entitlements

## Building

### Debug Build
```bash
xcodebuild -scheme VideoQuickLook -configuration Debug
```

### Release Build
```bash
xcodebuild -scheme VideoQuickLook -configuration Release
```

## Testing

### Manual Testing
1. Build and install the app
2. Enable extension in System Settings
3. Test with various video formats:
   - MP4/H.264, MOV/ProRes
   - MKV/H.265, MKV/AV1
   - WebM/VP9, TS/H.264

### Performance Testing
- Test with large files (≥20GB)
- Verify startup time ≤250ms for common formats
- Check memory usage during playback

## Key Implementation Notes

### VLCKit Integration
```swift
// Basic VLCKit setup
let mediaPlayer = VLCMediaPlayer()
let videoView = VLCVideoView()
mediaPlayer.drawable = videoView

// Hardware decode preference
mediaPlayer.media = VLCMedia(url: fileURL)
```

### Metadata Extraction
```swift
// Primary method via libVLC
let media = VLCMedia(url: fileURL)
media.parse(withOptions: .parseLocal)
let tracks = media.tracksInformation
```

### Quick Look Integration
```swift
func preparePreviewOfFile(at url: URL, completionHandler: @escaping (Error?) -> Void) {
    Task { @MainActor in
        // Load player and metadata asynchronously
    }
}
```

## Common Issues

### Extension Not Appearing
- Check bundle identifier configuration
- Verify Info.plist settings for Quick Look
- Ensure proper code signing
- Restart Quick Look daemon: `qlmanage -r`

### Playback Issues
- Verify VLCKit framework is properly embedded
- Check hardware decode capabilities
- Test software fallback paths

### Metadata Not Loading
- Ensure libVLC parsing completes
- Check async/await patterns
- Verify error handling for unsupported formats

## Debugging

### Quick Look Debugging
```bash
# Reset Quick Look cache
qlmanage -r cache

# Test specific file
qlmanage -p /path/to/video.mp4

# Debug extension loading
log stream --predicate 'category == "QuickLook"'
```

### VLCKit Debugging
- Enable VLCKit logging for media parsing issues
- Check libVLC version compatibility
- Verify codec availability

## Performance Optimization

1. **Async Loading**: Parse metadata on background queue
2. **Hardware Decode**: Prefer VideoToolbox when available
3. **Memory Management**: Release resources promptly
4. **UI Responsiveness**: Show skeleton states during loading