import SwiftUI

struct LoadingView: View {
    let loadingProgress: Double
    let loadingStatus: String
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                ProgressView(value: loadingProgress, total: 1.0)
                    .progressViewStyle(.linear)
                    .frame(width: 200)
                    .scaleEffect(1.2)
                
                VStack(spacing: 8) {
                    Text(loadingStatus.isEmpty ? "Loading media files..." : loadingStatus)
                        .font(.title2)
                        .foregroundColor(.white)
                    
                    if loadingProgress > 0 {
                        Text("\(Int(loadingProgress * 100))% complete")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            }
            .padding(40)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}