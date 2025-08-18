import SwiftUI
import AVKit

struct MediaDisplayView: View {
    let currentMedia: MediaFile?
    let currentPlayer: AVPlayer?
    let videoSize: VideoSize
    let showFavoritesOnly: Bool
    let toggleVideoSize: () -> Void
    
    var body: some View {
        Group {
            if let currentMedia = currentMedia {
                VStack(spacing: 16) {
                    // Video size toggle section
                    VStack(spacing: 8) {
                        HStack {
                            Spacer()
                            
                            // Video size toggle button (only for videos)
                            if currentMedia.type == .video {
                                Button(action: toggleVideoSize) {
                                    HStack(spacing: 4) {
                                        Image(systemName: videoSize.systemImage)
                                            .font(.caption)
                                        Text(videoSize.displayName)
                                            .font(.caption)
                                            .fontWeight(.medium)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                                .foregroundColor(.white)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    // Media content
                    Group {
                        switch currentMedia.type {
                        case .video:
                            if let player = currentPlayer {
                                CustomVideoPlayer(player: player)
                                    .aspectRatio(16/9, contentMode: .fit)
                                    .frame(
                                        maxWidth: videoSize.maxWidth,
                                        maxHeight: videoSize.maxHeight
                                    )
                                    .background(mediaBackgroundStyle)
                                    .clipShape(RoundedRectangle(cornerRadius: 20))
                            } else {
                                ProgressView()
                                    .scaleEffect(1.5)
                                    .frame(
                                        width: videoSize.maxWidth * 0.8,
                                        height: videoSize.maxHeight * 0.8
                                    )
                                    .background(mediaBackgroundStyle)
                            }
                        case .image:
                            AsyncImage(url: currentMedia.url) { image in
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(
                                        maxWidth: videoSize.maxWidth,
                                        maxHeight: videoSize.maxHeight
                                    )
                                    .background(mediaBackgroundStyle)
                                    .clipShape(RoundedRectangle(cornerRadius: 20))
                            } placeholder: {
                                ProgressView()
                                    .scaleEffect(1.5)
                                    .frame(
                                        width: videoSize.maxWidth * 0.8,
                                        height: videoSize.maxHeight * 0.8
                                    )
                                    .background(mediaBackgroundStyle)
                            }
                            .focusable()
                        }
                    }
                    .animation(.smooth(duration: 0.4), value: videoSize)
                    
                    // Keyboard shortcuts info
                    KeyboardShortcutsView(
                        currentMediaType: currentMedia.type,
                        showFavoritesOnly: showFavoritesOnly
                    )
                }
            } else {
                EmptyView()
            }
        }
    }
    
    private var mediaBackgroundStyle: some View {
        RoundedRectangle(cornerRadius: 24)
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(.white.opacity(0.1), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
}

struct KeyboardShortcutsView: View {
    let currentMediaType: MediaFile.MediaType
    let showFavoritesOnly: Bool
    
    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Group {
                    if currentMediaType == .video {
                        Text("← → Seek 10s • ↑↓ Navigate • L Like • D Delete • Space Play/Pause • T Toggle Size")
                    } else {
                        Text("← → Navigate • ↑↓ Navigate • L Like • D Delete • T Toggle Size")
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
                
                Spacer()
            }
            
            if showFavoritesOnly {
                HStack {
                    Text("❤️ Showing favorites only")
                        .font(.caption)
                        .foregroundColor(.red)
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}