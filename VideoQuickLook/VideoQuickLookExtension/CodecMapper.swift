import Foundation
import CoreMedia

class CodecMapper {
    
    // MARK: - Video Codec Mapping
    
    static func mapVideoCodec(_ fourCC: FourCharCode) -> String {
        switch fourCC {
        // H.264/AVC
        case kCMVideoCodecType_H264:
            return "H.264/AVC"
        case FourCharCode(0x61766331), // avc1
             FourCharCode(0x61766343): // avc3
            return "H.264/AVC"
            
        // H.265/HEVC
        case kCMVideoCodecType_HEVC:
            return "H.265/HEVC"
        case FourCharCode(0x68766331), // hvc1
             FourCharCode(0x68657631): // hev1
            return "H.265/HEVC"
            
        // AV1
        case FourCharCode(0x61763031): // av01
            return "AV1"
            
        // VP8/VP9
        case FourCharCode(0x56503830): // VP80
            return "VP8"
        case FourCharCode(0x56503930): // VP90
            return "VP9"
            
        // MPEG codecs
        case kCMVideoCodecType_MPEG4Video:
            return "MPEG-4 Part 2"
        case kCMVideoCodecType_MPEG2Video:
            return "MPEG-2"
        case kCMVideoCodecType_MPEG1Video:
            return "MPEG-1"
            
        // Apple ProRes
        case kCMVideoCodecType_AppleProRes4444XQ:
            return "Apple ProRes 4444 XQ"
        case kCMVideoCodecType_AppleProRes4444:
            return "Apple ProRes 4444"
        case kCMVideoCodecType_AppleProRes422HQ:
            return "Apple ProRes 422 HQ"
        case kCMVideoCodecType_AppleProRes422:
            return "Apple ProRes 422"
        case kCMVideoCodecType_AppleProRes422LT:
            return "Apple ProRes 422 LT"
        case kCMVideoCodecType_AppleProRes422Proxy:
            return "Apple ProRes 422 Proxy"
        case kCMVideoCodecType_AppleProResRAW:
            return "Apple ProRes RAW"
        case kCMVideoCodecType_AppleProResRAWHQ:
            return "Apple ProRes RAW HQ"
            
        // DV
        case kCMVideoCodecType_DV_NTSC:
            return "DV NTSC"
        case kCMVideoCodecType_DV_PAL:
            return "DV PAL"
        case kCMVideoCodecType_DVCPro50NTSC:
            return "DVCPro50 NTSC"
        case kCMVideoCodecType_DVCPro50PAL:
            return "DVCPro50 PAL"
        case kCMVideoCodecType_DVCPROHD720p60:
            return "DVCPRO HD 720p60"
        case kCMVideoCodecType_DVCPROHD720p50:
            return "DVCPRO HD 720p50"
        case kCMVideoCodecType_DVCPROHD1080i60:
            return "DVCPRO HD 1080i60"
        case kCMVideoCodecType_DVCPROHD1080i50:
            return "DVCPRO HD 1080i50"
            
        // Motion JPEG
        case kCMVideoCodecType_JPEG:
            return "Motion JPEG"
        case kCMVideoCodecType_JPEG_OpenDML:
            return "Motion JPEG OpenDML"
            
        // Others
        case kCMVideoCodecType_Animation:
            return "QuickTime Animation"
        case kCMVideoCodecType_Cinepak:
            return "Cinepak"
        case kCMVideoCodecType_H263:
            return "H.263"
            
        default:
            return fourCCToString(fourCC)
        }
    }
    
    // MARK: - Audio Codec Mapping
    
    static func mapAudioCodec(_ fourCC: FourCharCode) -> String {
        switch fourCC {
        // AAC variants
        case kAudioFormatMPEG4AAC:
            return "AAC"
        case kAudioFormatMPEG4AAC_HE:
            return "HE-AAC"
        case kAudioFormatMPEG4AAC_HE_V2:
            return "HE-AAC v2"
        case kAudioFormatMPEG4AAC_LD:
            return "AAC-LD"
        case kAudioFormatMPEG4AAC_ELD:
            return "AAC-ELD"
        case kAudioFormatMPEG4AAC_ELD_SBR:
            return "AAC-ELD SBR"
        case kAudioFormatMPEG4AAC_Spatial:
            return "AAC Spatial"
            
        // AC-3/E-AC-3
        case kAudioFormatAC3:
            return "AC-3"
        case kAudioFormatEnhancedAC3:
            return "E-AC-3"
            
        // DTS
        case FourCharCode(0x64747320): // dts (space)
            return "DTS"
        case FourCharCode(0x64747368): // dtsh
            return "DTS-HD"
        case FourCharCode(0x6474736c): // dtsl
            return "DTS-HD Lossless"
            
        // MP3
        case kAudioFormatMPEGLayer3:
            return "MP3"
        case kAudioFormatMPEGLayer2:
            return "MP2"
        case kAudioFormatMPEGLayer1:
            return "MP1"
            
        // PCM variants
        case kAudioFormatLinearPCM:
            return "PCM"
        case kAudioFormat24BitPCM:
            return "PCM 24-bit"
        case kAudioFormat32BitPCM:
            return "PCM 32-bit"
            
        // Lossless
        case kAudioFormatAppleLossless:
            return "Apple Lossless (ALAC)"
        case FourCharCode(0x666C6163): // flac
            return "FLAC"
            
        // Vorbis/Opus
        case FourCharCode(0x766F7262): // vorb
            return "Vorbis"
        case FourCharCode(0x4F707573): // Opus
            return "Opus"
            
        // Legacy formats
        case kAudioFormatAMR:
            return "AMR"
        case kAudioFormatAMR_WB:
            return "AMR-WB"
        case kAudioFormatQDesign:
            return "QDesign"
        case kAudioFormatQDesign2:
            return "QDesign2"
        case kAudioFormatQUALCOMM:
            return "QUALCOMM PureVoice"
        case kAudioFormatMPEG4CELP:
            return "MPEG-4 CELP"
        case kAudioFormatMPEG4HVXC:
            return "MPEG-4 HVXC"
        case kAudioFormatMPEG4TwinVQ:
            return "MPEG-4 TwinVQ"
            
        default:
            return fourCCToString(fourCC)
        }
    }
    
    // MARK: - Helper Functions
    
    private static func fourCCToString(_ fourCC: FourCharCode) -> String {
        let chars = [
            Character(UnicodeScalar((fourCC >> 24) & 0xFF)!),
            Character(UnicodeScalar((fourCC >> 16) & 0xFF)!),
            Character(UnicodeScalar((fourCC >> 8) & 0xFF)!),
            Character(UnicodeScalar(fourCC & 0xFF)!)
        ]
        
        let string = String(chars)
        
        // Check if all characters are printable
        if string.allSatisfy({ $0.isASCII && !$0.isWhitespace && !$0.isNewline }) {
            return string
        } else {
            return String(format: "0x%08X", fourCC)
        }
    }
    
    // MARK: - Codec Categories
    
    static func isLosslessVideoCodec(_ fourCC: FourCharCode) -> Bool {
        switch fourCC {
        case kCMVideoCodecType_AppleProRes4444XQ,
             kCMVideoCodecType_AppleProRes4444,
             kCMVideoCodecType_AppleProResRAW,
             kCMVideoCodecType_AppleProResRAWHQ,
             kCMVideoCodecType_Animation:
            return true
        default:
            return false
        }
    }
    
    static func isLosslessAudioCodec(_ fourCC: FourCharCode) -> Bool {
        switch fourCC {
        case kAudioFormatLinearPCM,
             kAudioFormat24BitPCM,
             kAudioFormat32BitPCM,
             kAudioFormatAppleLossless,
             FourCharCode(0x666C6163): // flac
            return true
        default:
            return false
        }
    }
    
    static func isHDRCapableCodec(_ fourCC: FourCharCode) -> Bool {
        switch fourCC {
        case kCMVideoCodecType_HEVC,
             FourCharCode(0x68766331), // hvc1
             FourCharCode(0x68657631), // hev1
             FourCharCode(0x61763031), // av01 (AV1)
             FourCharCode(0x56503930), // VP90 (VP9)
             kCMVideoCodecType_AppleProRes4444XQ,
             kCMVideoCodecType_AppleProRes4444,
             kCMVideoCodecType_AppleProResRAW,
             kCMVideoCodecType_AppleProResRAWHQ:
            return true
        default:
            return false
        }
    }
}