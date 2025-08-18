import SwiftUI

struct HeaderView: View {
    let currentMedia: MediaFile?
    let currentIndex: Int
    let filteredMediaFiles: [MediaFile]
    let mediaFiles: [MediaFile]
    let showFavoritesOnly: Bool
    let totalSize: String
    let showSidebar: Bool
    let selectFolder: () -> Void
    let showSettings: () -> Void
    let toggleSidebar: () -> Void
    let isFileLiked: (URL) -> Bool
    
    var body: some View {
        HStack {
            // App title and info
            HStack(spacing: 12) {
                Image(systemName: "sparkles.rectangle.stack")
                    .font(.title2)
                    .foregroundColor(.accentColor)
                
                VStack(alignment: .leading, spacing: 2) {
                    if let currentMedia = currentMedia {
                        HStack(spacing: 8) {
                            Text(currentMedia.name)
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .lineLimit(1)
                            
                            if isFileLiked(currentMedia.url) {
                                Image(systemName: "heart.fill")
                                    .foregroundColor(.red)
                                    .font(.caption)
                            }
                        }
                        
                        HStack(spacing: 12) {
                            Group {
                                if showFavoritesOnly {
                                    Text("\(currentIndex + 1) of \(filteredMediaFiles.count) favorites")
                                } else {
                                    Text("\(currentIndex + 1) of \(filteredMediaFiles.count) files")
                                }
                            }
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.7))
                            
                            Text(currentMedia.formattedSize)
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.7))
                            
                            Text(currentMedia.type.displayName)
                                .font(.caption)
                                .foregroundColor(.accentColor)
                            
                            Text("Total: \(totalSize)")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.7))
                        }
                    } else {
                        Text("Media Cleaner")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        if !mediaFiles.isEmpty {
                            VStack(alignment: .leading, spacing: 2) {
                                Group {
                                    if showFavoritesOnly {
                                        Text("\(filteredMediaFiles.count) of \(mediaFiles.count) files (favorites only)")
                                    } else {
                                        Text("\(mediaFiles.count) files loaded")
                                    }
                                }
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.7))
                                
                                Text("Total size: \(totalSize)")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                    }
                }
            }
            
            Spacer()
            
            // Header controls
            HStack(spacing: 12) {
                // Select folder button
                Button(action: selectFolder) {
                    HStack(spacing: 6) {
                        Image(systemName: "folder")
                        Text("Change Folder")
                    }
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .foregroundColor(.white)
                
                // Settings button
                Button(action: showSettings) {
                    Image(systemName: "gear")
                        .font(.title3)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.white)
                
                // Sidebar toggle
                Button(action: toggleSidebar) {
                    Image(systemName: showSidebar ? "sidebar.left" : "sidebar.right")
                        .font(.title3)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.white)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 0)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.clear, .black.opacity(0.1)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .ignoresSafeArea(.all)
        )
    }
}