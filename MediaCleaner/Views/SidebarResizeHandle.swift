import SwiftUI

struct SidebarResizeHandle: View {
    @Binding var sidebarWidth: CGFloat
    let videoSize: VideoSize
    
    var body: some View {
        Rectangle()
            .fill(Color.clear)
            .frame(width: 4)
            .contentShape(Rectangle())
            .background(
                Rectangle()
                    .fill(.white.opacity(0.05))
                    .frame(width: 1)
                    .opacity(0.5)
            )
            .onHover { hovering in
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        // Determine appropriate constraints based on video size
                        let minWidth: CGFloat = 200
                        let maxWidth: CGFloat = videoSize == .compact ? 400 : 600
                        let newWidth = max(minWidth, min(maxWidth, sidebarWidth + value.translation.width))
                        sidebarWidth = newWidth
                    }
            )
    }
}