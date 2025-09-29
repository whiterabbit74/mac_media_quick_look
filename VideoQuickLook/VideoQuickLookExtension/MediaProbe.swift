import Foundation
import AVFoundation

// MARK: - Data Models

struct MediaInfo {
    let containerFormat: String
    let duration: TimeInterval
    let fileSize: Int64
    let filePath: String
    let videoTracks: [VideoTrack]
    let audioTracks: [AudioTrack]
}

struct VideoTrack {
    let codecName: String
    let width: Int
    let height: Int
    let frameRate: Double?
    let bitrate: Int?
    let pixelFormat: String?
    let colorSpace: String?
    let hdrInfo: HDRInfo?
}

struct AudioTrack {
    let codecName: String
    let channels: Int
    let sampleRate: Int
    let bitrate: Int?
    let channelLayout: String?
}

struct HDRInfo {
    let transferFunction: String?
    let colorPrimaries: String?
    let isHDR: Bool
}

// MARK: - MediaProbe

class MediaProbe {
    
    static func probe(_ url: URL) async throws -> MediaInfo {
        // In real implementation, this would primarily use VLCKit
        // For now, using AVFoundation as fallback
        return try await probeWithAVFoundation(url)
    }
    
    private static func probeWithAVFoundation(_ url: URL) async throws -> MediaInfo {
        let asset = AVAsset(url: url)
        
        // Load basic properties
        let duration = try await asset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)
        
        // Get file size
        let fileSize = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        
        // Get container format
        let containerFormat = getContainerFormat(from: url)
        
        // Load tracks
        let tracks = try await asset.loadTracks(withMediaType: .video) + 
                    await asset.loadTracks(withMediaType: .audio)
        
        var videoTracks: [VideoTrack] = []
        var audioTracks: [AudioTrack] = []
        
        for track in tracks {
            let mediaType = try await track.load(.mediaType)
            
            if mediaType == .video {
                let videoTrack = try await extractVideoTrack(from: track)
                videoTracks.append(videoTrack)
            } else if mediaType == .audio {
                let audioTrack = try await extractAudioTrack(from: track)
                audioTracks.append(audioTrack)
            }
        }
        
        return MediaInfo(
            containerFormat: containerFormat,
            duration: durationSeconds,
            fileSize: Int64(fileSize),
            filePath: url.path,
            videoTracks: videoTracks,
            audioTracks: audioTracks
        )
    }
    
    private static func extractVideoTrack(from track: AVAssetTrack) async throws -> VideoTrack {
        let formatDescriptions = try await track.load(.formatDescriptions)
        let naturalSize = try await track.load(.naturalSize)
        let nominalFrameRate = try await track.load(.nominalFrameRate)
        let estimatedDataRate = try await track.load(.estimatedDataRate)
        
        var codecName = "Unknown"
        var pixelFormat: String?
        var colorSpace: String?
        var hdrInfo: HDRInfo?
        
        if let formatDescription = formatDescriptions.first {
            let fourCC = CMFormatDescriptionGetMediaSubType(formatDescription)
            codecName = CodecMapper.mapVideoCodec(fourCC)
            
            // Extract additional video properties
            if let videoFormatDescription = formatDescription as? CMVideoFormatDescription {
                pixelFormat = getPixelFormat(from: videoFormatDescription)
                colorSpace = getColorSpace(from: videoFormatDescription)
                hdrInfo = getHDRInfo(from: videoFormatDescription)
            }
        }
        
        return VideoTrack(
            codecName: codecName,
            width: Int(naturalSize.width),
            height: Int(naturalSize.height),
            frameRate: nominalFrameRate > 0 ? Double(nominalFrameRate) : nil,
            bitrate: estimatedDataRate > 0 ? Int(estimatedDataRate) : nil,
            pixelFormat: pixelFormat,
            colorSpace: colorSpace,
            hdrInfo: hdrInfo
        )
    }
    
    private static func extractAudioTrack(from track: AVAssetTrack) async throws -> AudioTrack {
        let formatDescriptions = try await track.load(.formatDescriptions)
        let estimatedDataRate = try await track.load(.estimatedDataRate)
        
        var codecName = "Unknown"
        var channels = 0
        var sampleRate = 0
        var channelLayout: String?
        
        if let formatDescription = formatDescriptions.first {
            let fourCC = CMFormatDescriptionGetMediaSubType(formatDescription)
            codecName = CodecMapper.mapAudioCodec(fourCC)
            
            if let audioFormatDescription = formatDescription as? CMAudioFormatDescription {
                let basicDescription = CMAudioFormatDescriptionGetStreamBasicDescription(audioFormatDescription)
                if let description = basicDescription?.pointee {
                    channels = Int(description.mChannelsPerFrame)
                    sampleRate = Int(description.mSampleRate)
                }
                
                // Get channel layout if available
                if let layout = CMAudioFormatDescriptionGetChannelLayout(audioFormatDescription, sizeOut: nil) {
                    channelLayout = getChannelLayoutDescription(from: layout.pointee)
                }
            }
        }
        
        return AudioTrack(
            codecName: codecName,
            channels: channels,
            sampleRate: sampleRate,
            bitrate: estimatedDataRate > 0 ? Int(estimatedDataRate) : nil,
            channelLayout: channelLayout
        )
    }
    
    // MARK: - Helper Functions
    
    private static func getContainerFormat(from url: URL) -> String {
        let pathExtension = url.pathExtension.lowercased()
        
        switch pathExtension {
        case "mp4": return "MP4"
        case "mov": return "QuickTime"
        case "mkv": return "Matroska"
        case "webm": return "WebM"
        case "avi": return "AVI"
        case "m4v": return "iTunes Video"
        case "m2ts", "mts": return "MPEG-2 TS"
        case "ts": return "Transport Stream"
        case "vob": return "DVD Video"
        case "wmv": return "Windows Media"
        case "flv": return "Flash Video"
        case "ogv": return "Ogg Video"
        default: return pathExtension.uppercased()
        }
    }
    
    private static func getPixelFormat(from formatDescription: CMVideoFormatDescription) -> String? {
        let pixelFormat = CMFormatDescriptionGetMediaSubType(formatDescription)
        
        switch pixelFormat {
        case kCVPixelFormatType_420YpCbCr8Planar: return "YUV 4:2:0 8-bit"
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange: return "YUV 4:2:0 10-bit"
        case kCVPixelFormatType_422YpCbCr8: return "YUV 4:2:2 8-bit"
        case kCVPixelFormatType_444YpCbCr8: return "YUV 4:4:4 8-bit"
        case kCVPixelFormatType_32ARGB: return "ARGB 8-bit"
        case kCVPixelFormatType_32BGRA: return "BGRA 8-bit"
        default: return nil
        }
    }
    
    private static func getColorSpace(from formatDescription: CMVideoFormatDescription) -> String? {
        // Extract color space information from format description
        // This is a simplified implementation
        if let colorPrimaries = CMFormatDescriptionGetExtension(
            formatDescription, 
            extensionKey: kCMFormatDescriptionExtension_ColorPrimaries
        ) as? String {
            return colorPrimaries
        }
        return nil
    }
    
    private static func getHDRInfo(from formatDescription: CMVideoFormatDescription) -> HDRInfo? {
        let transferFunction = CMFormatDescriptionGetExtension(
            formatDescription,
            extensionKey: kCMFormatDescriptionExtension_TransferFunction
        ) as? String
        
        let colorPrimaries = CMFormatDescriptionGetExtension(
            formatDescription,
            extensionKey: kCMFormatDescriptionExtension_ColorPrimaries
        ) as? String
        
        let isHDR = transferFunction == kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String ||
                   transferFunction == kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String
        
        if isHDR || transferFunction != nil || colorPrimaries != nil {
            return HDRInfo(
                transferFunction: transferFunction,
                colorPrimaries: colorPrimaries,
                isHDR: isHDR
            )
        }
        
        return nil
    }
    
    private static func getChannelLayoutDescription(from layout: AudioChannelLayout) -> String {
        switch layout.mChannelLayoutTag {
        case kAudioChannelLayoutTag_Mono: return "Mono"
        case kAudioChannelLayoutTag_Stereo: return "Stereo"
        case kAudioChannelLayoutTag_StereoHeadphones: return "Stereo (Headphones)"
        case kAudioChannelLayoutTag_MPEG_5_1_A: return "5.1 Surround"
        case kAudioChannelLayoutTag_MPEG_7_1_A: return "7.1 Surround"
        case kAudioChannelLayoutTag_Quadraphonic: return "Quadraphonic"
        default: return "\\(layout.mNumberChannels) channels"
        }
    }
}