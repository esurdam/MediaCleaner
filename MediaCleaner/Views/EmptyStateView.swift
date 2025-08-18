import SwiftUI

struct EmptyStateView: View {
    let dragOver: Bool
    let selectFolder: () -> Void
    
    var body: some View {
        VStack(spacing: 30) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 80))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, .gray],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            
            VStack(spacing: 12) {
                Text("Media Cleaner")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(white: 0.8)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                
                Text("Drop a folder here or click to select")
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            
            Button(action: selectFolder) {
                HStack(spacing: 12) {
                    Image(systemName: "folder.badge.plus")
                        .font(.title2)
                    Text("Select Media Folder")
                        .font(.title2)
                        .fontWeight(.medium)
                }
                .padding(.horizontal, 30)
                .padding(.vertical, 15)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(.white.opacity(0.2), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            .scaleEffect(dragOver ? 1.05 : 1.0)
            .animation(.spring(response: 0.3), value: dragOver)
        }
        .scaleEffect(dragOver ? 1.02 : 1.0)
        .animation(.spring(response: 0.3), value: dragOver)
    }
}