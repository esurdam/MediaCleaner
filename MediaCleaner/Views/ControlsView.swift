import SwiftUI

struct ControlsView: View {
    let currentIndex: Int
    let currentMedia: MediaFile?
    let filteredMediaFiles: [MediaFile]
    let isFileLiked: (URL) -> Bool
    let previousMedia: () -> Void
    let nextMedia: () -> Void
    let handleDelete: () -> Void
    let toggleLikeMedia: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Button(action: previousMedia) {
                Label("Previous", systemImage: "chevron.left")
                    .font(.system(size: 14, weight: .medium))
            }
            .disabled(currentIndex <= 0)
            .buttonStyle(MacOSButtonStyle(style: .secondary))
            
            Button(action: handleDelete) {
                Label("Delete", systemImage: "trash")
                    .font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(MacOSButtonStyle(style: .destructive))
            
            Button(action: toggleLikeMedia) {
                let isLiked = currentMedia != nil && isFileLiked(currentMedia!.url)
                Label(isLiked ? "Unlike" : "Like", systemImage: isLiked ? "heart.slash" : "heart")
                    .font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(MacOSButtonStyle(style: (currentMedia != nil && isFileLiked(currentMedia!.url)) ? .secondary : .constructive))
            
            Button(action: nextMedia) {
                Label("Next", systemImage: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
            }
            .disabled(currentIndex >= filteredMediaFiles.count - 1)
            .buttonStyle(MacOSButtonStyle(style: .secondary))
        }
    }
}