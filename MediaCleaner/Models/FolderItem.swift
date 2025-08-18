import Foundation

struct FolderItem: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let name: String
    let isFolder: Bool
    let mediaFiles: [MediaFile]
    let subfolders: [FolderItem]
    let mediaCount: Int
    let totalMediaCount: Int // Includes files in subfolders
    var isExpanded: Bool = false
    
    var displayName: String {
        if isFolder {
            return totalMediaCount > 0 ? "\(name) (\(totalMediaCount))" : name
        } else {
            return name
        }
    }
    
    var systemImage: String {
        if isFolder {
            return isExpanded ? "folder.fill.badge.minus" : (totalMediaCount > 0 ? "folder.fill" : "folder")
        } else {
            // For individual media files
            if let mediaFile = mediaFiles.first {
                return mediaFile.type.systemImage
            }
            return "doc.fill"
        }
    }
    
    func toggleExpanded() -> FolderItem {
        return FolderItem(
            url: url,
            name: name,
            isFolder: isFolder,
            mediaFiles: mediaFiles,
            subfolders: subfolders,
            mediaCount: mediaCount,
            totalMediaCount: totalMediaCount,
            isExpanded: !isExpanded
        )
    }
}