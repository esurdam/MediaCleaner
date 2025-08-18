import Foundation
import UniformTypeIdentifiers

struct MediaFile: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let name: String
    let size: Int64
    let type: MediaType
    let creationDate: Date?
    
    enum MediaType: String, CaseIterable {
        case video = "video"
        case image = "image"
        
        var displayName: String {
            switch self {
            case .video: return "Video"
            case .image: return "Image"
            }
        }
        
        var systemImage: String {
            switch self {
            case .video: return "video.fill"
            case .image: return "photo.fill"
            }
        }
    }
    
    init?(url: URL) {
        guard url.isFileURL else { return nil }
        
        self.url = url
        self.name = url.lastPathComponent
        
        // Get file size
        do {
            let resourceValues = try url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            self.size = Int64(resourceValues.fileSize ?? 0)
            self.creationDate = resourceValues.creationDate
        } catch {
            self.size = 0
            self.creationDate = nil
        }
        
        // Determine media type
        let fileExtension = url.pathExtension.lowercased()
        if Self.videoExtensions.contains(fileExtension) {
            self.type = .video
        } else if Self.imageExtensions.contains(fileExtension) {
            self.type = .image
        } else {
            return nil
        }
    }
    
    private static let videoExtensions = [
        "mp4", "mov", "avi", "mkv", "wmv", "flv", "webm", "m4v", "3gp", "mpg", "mpeg"
    ]
    
    private static let imageExtensions = [
        "jpg", "jpeg", "png", "gif", "bmp", "tiff", "heic", "webp", "svg"
    ]
    
    // Fast check without creating MediaFile object
    static func isMediaFile(url: URL) -> Bool {
        let fileExtension = url.pathExtension.lowercased()
        return videoExtensions.contains(fileExtension) || imageExtensions.contains(fileExtension)
    }
    
    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
    
    var formattedDate: String {
        guard let creationDate = creationDate else { return "Unknown" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: creationDate)
    }
}