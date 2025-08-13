import SwiftUI
import AVKit
import AVFoundation
import UniformTypeIdentifiers

// Custom video player wrapper to avoid VideoPlayer crashes
struct CustomVideoPlayer: NSViewRepresentable {
    let player: AVPlayer
    
    func makeNSView(context: Context) -> AVPlayerView {
        let playerView = AVPlayerView()
        playerView.player = player
        playerView.controlsStyle = .default  // Show full controls including timeline
        playerView.videoGravity = .resizeAspect
        playerView.showsFrameSteppingButtons = false  // Hide frame stepping for cleaner look
        playerView.showsSharingServiceButton = false  // Hide sharing button
        playerView.showsFullScreenToggleButton = false  // Hide fullscreen toggle
        
        // Ensure player view expands to fill container
        playerView.translatesAutoresizingMaskIntoConstraints = false
        
        return playerView
    }
    
    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        nsView.player = player
        nsView.videoGravity = .resizeAspect
        nsView.controlsStyle = .default
        nsView.showsFrameSteppingButtons = false
        nsView.showsSharingServiceButton = false
        nsView.showsFullScreenToggleButton = false
    }
}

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

struct ContentView: View {
    @State private var mediaFiles: [MediaFile] = []
    @State private var currentIndex: Int = 0
    @State private var showDeleteConfirmation = false
    @State private var dontAskAgain = false
    @State private var isLoading = false
    @State private var dragOver = false
    @State private var currentPlayer: AVPlayer?
    @State private var videoSize: VideoSize = .medium
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var showPermanentDeleteAlert = false
    @State private var mediaToDeletePermanently: MediaFile?
    @State private var showSidebar = true
    @State private var selectedFolderURL: URL?
    @State private var rootFolderURL: URL? // Keep track of original root selection
    @State private var currentFolderURL: URL?
    @State private var folderStructure: [FolderItem] = []
    @State private var expandedFolders: Set<URL> = []
    @State private var loadingProgress: Double = 0.0
    @State private var loadingStatus: String = ""
    @State private var showNoMediaAlert = false
    @State private var noMediaMessage = ""
    @State private var playerUpdateTask: Task<Void, Never>?
    @State private var showFavoritesOnly = false
    
    enum VideoSize: CaseIterable {
        case small, medium, large, fullscreen
        
        var maxHeight: CGFloat {
            switch self {
            case .small: return 300
            case .medium: return 500
            case .large: return 700
            case .fullscreen: return .infinity
            }
        }
        
        var maxWidth: CGFloat {
            switch self {
            case .small: return 533  // 16:9 ratio for 300 height
            case .medium: return 889 // 16:9 ratio for 500 height
            case .large: return 1244 // 16:9 ratio for 700 height
            case .fullscreen: return .infinity
            }
        }
        
        var displayName: String {
            switch self {
            case .small: return "Small"
            case .medium: return "Medium"
            case .large: return "Large"
            case .fullscreen: return "Fullscreen"
            }
        }
        
        var systemImage: String {
            switch self {
            case .small: return "rectangle.compress.vertical"
            case .medium: return "rectangle"
            case .large: return "rectangle.expand.vertical"
            case .fullscreen: return "arrow.up.left.and.arrow.down.right"
            }
        }
        
        func next() -> VideoSize {
            let allCases = VideoSize.allCases
            guard let currentIndex = allCases.firstIndex(of: self) else { return .medium }
            let nextIndex = (currentIndex + 1) % allCases.count
            return allCases[nextIndex]
        }
    }
    
    private var filteredMediaFiles: [MediaFile] {
        if showFavoritesOnly {
            return mediaFiles.filter { isFileLiked($0.url) }
        } else {
            return mediaFiles
        }
    }
    
    private var currentMedia: MediaFile? {
        guard currentIndex < filteredMediaFiles.count else { return nil }
        return filteredMediaFiles[currentIndex]
    }
    
    private var totalSize: String {
        let total = mediaFiles.reduce(0) { $0 + $1.size }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }
    
    var body: some View {
        ZStack {
            // Background with modern glassmorphism effect
            backgroundView
            
            if mediaFiles.isEmpty {
                emptyStateView
            } else {
                HStack(spacing: 0) {
                    if showSidebar {
                        sidebarView
                            .frame(width: 280)
                            .transition(.move(edge: .leading))
                    }
                    
                    mainContentView
                        .frame(maxWidth: .infinity)
                }
                .animation(.smooth(duration: 0.3), value: showSidebar)
            }
            
            if isLoading {
                loadingView
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $dragOver) { providers in
            handleDrop(providers: providers)
        }
        .alert("Delete File?", isPresented: $showDeleteConfirmation) {
            deleteConfirmationAlert
        }
        .alert("Error", isPresented: $showErrorAlert) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
        .alert("Permanent Delete", isPresented: $showPermanentDeleteAlert) {
            Button("Cancel", role: .cancel) { 
                mediaToDeletePermanently = nil 
            }
            Button("Delete Permanently", role: .destructive) {
                if let media = mediaToDeletePermanently {
                    performPermanentDelete(media)
                }
                mediaToDeletePermanently = nil
            }
        } message: {
            Text("This file is on an external volume that doesn't support Trash. Do you want to permanently delete \"\(mediaToDeletePermanently?.name ?? "this file")\"? This action cannot be undone.")
        }
        .alert("No Media Files", isPresented: $showNoMediaAlert) {
            Button("OK") { }
        } message: {
            Text(noMediaMessage)
        }
        .focusable()
        .onKeyPress { keyPress in
            handleKeyPress(keyPress)
        }
        .onChange(of: currentIndex) { oldValue, newValue in
            print("Index changed from \(oldValue) to \(newValue)")
            updatePlayer()
        }
        .onChange(of: mediaFiles) { oldValue, newValue in
            print("Media files changed from \(oldValue.count) to \(newValue.count)")
            updatePlayer()
        }
        .onChange(of: showFavoritesOnly) { oldValue, newValue in
            // Reset to first item when toggling filter
            currentIndex = 0
            updatePlayer()
        }
        .onAppear {
            updatePlayer()
        }
        .onDisappear {
            // Clean up player when view disappears
            playerUpdateTask?.cancel()
            currentPlayer?.pause()
            currentPlayer = nil
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Background View
    private var backgroundView: some View {
        ZStack {
            // Base gradient
            LinearGradient(
                colors: [
                    Color.black,
                    Color(red: 0.05, green: 0.05, blue: 0.1),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            
            // Subtle color overlays
            RadialGradient(
                colors: [
                    Color.purple.opacity(0.15),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 400
            )
            
            RadialGradient(
                colors: [
                    Color.blue.opacity(0.1),
                    Color.clear
                ],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 300
            )
        }
        .ignoresSafeArea()
    }
    
    // MARK: - Empty State View
    private var emptyStateView: some View {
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
    
    // MARK: - Header View
    private var headerView: some View {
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
                
                // Favorites filter
                Button(action: { showFavoritesOnly.toggle() }) {
                    HStack(spacing: 6) {
                        Image(systemName: showFavoritesOnly ? "heart.fill" : "heart")
                        Text(showFavoritesOnly ? "Show All" : "Favorites")
                    }
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .foregroundColor(showFavoritesOnly ? .red : .white)
                
                // Sidebar toggle
                Button(action: { showSidebar.toggle() }) {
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
        .padding(.top, 20) // Extra top padding to account for window chrome
        .padding(.bottom, 12)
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
    
    // MARK: - Main Content View
    private var mainContentView: some View {
        VStack(spacing: 0) {
            // Header at top - full width
            headerView
                .frame(maxWidth: .infinity)
            
            // Main content area - no scrolling
            VStack(spacing: 20) {
                // Media display area
                mediaDisplayView
                
                // Control buttons
                controlsView
                
                Spacer() // Push content to top
            }
            .padding(30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    
    // MARK: - Sidebar View
    private var sidebarView: some View {
        VStack(spacing: 0) {
            // Sidebar header with navigation
            VStack(spacing: 0) {
                HStack {
                    Text("Folders")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Parent folder navigation
                    if let currentFolder = currentFolderURL,
                       let parentFolder = getParentFolder(of: currentFolder) {
                        Button(action: { 
                            loadMediaFiles(from: parentFolder)
                        }) {
                            Image(systemName: "arrow.up")
                                .font(.caption)
                                .padding(6)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                
                // Current folder breadcrumb
                if let currentFolder = currentFolderURL {
                    HStack {
                        Text(currentFolder.lastPathComponent)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
            .background(.ultraThinMaterial)
            
            Divider()
                .background(.white.opacity(0.2))
            
            // Folder tree
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if let selectedFolder = selectedFolderURL {
                        // Root folder
                        let rootFolder = FolderItem(
                            url: selectedFolder,
                            name: selectedFolder.lastPathComponent,
                            isFolder: true,
                            mediaFiles: [],
                            subfolders: folderStructure,
                            mediaCount: 0,
                            totalMediaCount: calculateTotalMediaCount(folderStructure) + mediaFiles.count,
                            isExpanded: true
                        )
                        
                        FolderRowView(
                            item: rootFolder,
                            level: 0,
                            isSelected: currentFolderURL == selectedFolder,
                            isCurrentlyViewing: currentFolderURL == selectedFolder,
                            onSelect: loadFolderMedia,
                            onToggleExpand: { _ in },
                            onFileSelect: selectMediaFile
                        )
                        
                        // Root level media files
                        if !mediaFiles.isEmpty {
                            ForEach(showFavoritesOnly ? mediaFiles.filter { isFileLiked($0.url) } : mediaFiles, id: \.id) { mediaFile in
                                MediaFileRowView(
                                    mediaFile: mediaFile,
                                    level: 1,
                                    isSelected: mediaFile.id == currentMedia?.id,
                                    onSelect: selectMediaFile
                                )
                            }
                        }
                        
                        // Recursive folder structure
                        ForEach(folderStructure, id: \.id) { folder in
                            FolderTreeView(
                                folder: folder,
                                level: 1,
                                currentFolderURL: currentFolderURL,
                                expandedFolders: expandedFolders,
                                showFavoritesOnly: showFavoritesOnly,
                                onFolderSelect: loadFolderMedia,
                                onToggleExpand: toggleFolderExpansion,
                                onFileSelect: selectMediaFile
                            )
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            .background(.ultraThinMaterial.opacity(0.5))
        }
        .background(.ultraThinMaterial)
        .overlay(
            Rectangle()
                .frame(width: 1)
                .foregroundColor(.white.opacity(0.1)),
            alignment: .trailing
        )
    }
    
    // MARK: - Header View
    // MARK: - Media Display View
    private var mediaDisplayView: some View {
        Group {
            if let currentMedia = currentMedia {
                VStack(spacing: 16) {
                    // Video size toggle (only for videos) - minimal info section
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
                                        maxWidth: videoSize == .fullscreen ? .infinity : videoSize.maxWidth,
                                        maxHeight: videoSize == .fullscreen ? .infinity : videoSize.maxHeight
                                    )
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(.ultraThinMaterial)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .stroke(.white.opacity(0.1), lineWidth: 1)
                                            )
                                            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 20))
                            } else {
                                ProgressView()
                                    .scaleEffect(1.5)
                                    .frame(
                                        width: videoSize == .fullscreen ? 800 : videoSize.maxWidth * 0.8,
                                        height: videoSize == .fullscreen ? 450 : videoSize.maxHeight * 0.8
                                    )
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(.ultraThinMaterial)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .stroke(.white.opacity(0.1), lineWidth: 1)
                                            )
                                            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
                                    )
                            }
                        case .image:
                            AsyncImage(url: currentMedia.url) { image in
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(
                                        maxWidth: videoSize == .fullscreen ? .infinity : videoSize.maxWidth,
                                        maxHeight: videoSize == .fullscreen ? .infinity : videoSize.maxHeight
                                    )
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(.ultraThinMaterial)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .stroke(.white.opacity(0.1), lineWidth: 1)
                                            )
                                            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 20))
                            } placeholder: {
                                ProgressView()
                                    .scaleEffect(1.5)
                                    .frame(
                                        width: videoSize == .fullscreen ? 800 : videoSize.maxWidth * 0.8,
                                        height: videoSize == .fullscreen ? 450 : videoSize.maxHeight * 0.8
                                    )
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(.ultraThinMaterial)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .stroke(.white.opacity(0.1), lineWidth: 1)
                                            )
                                            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
                                    )
                            }
                            .focusable()
                        }
                    }
                    .animation(.smooth(duration: 0.4), value: videoSize)
                    
                    // Keyboard shortcuts info
                    HStack {
                        Text("← → Navigate • ↑↓ Navigate • L Like/Unlike • D Delete • Space Play/Pause • T Resize")
                        
                        if showFavoritesOnly {
                            Text("• ❤️ Showing favorites only")
                                .foregroundColor(.red)
                        }
                    }
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
    
    // MARK: - Controls View
    private var controlsView: some View {
        HStack(spacing: 16) {
            Button(action: previousMedia) {
                Label("Previous", systemImage: "chevron.left")
                    .font(.title2)
                    .fontWeight(.medium)
            }
            .disabled(currentIndex <= 0)
            .buttonStyle(ModernButtonStyle(style: .secondary))
            
            Button(action: { handleDelete() }) {
                HStack(spacing: 8) {
                    Image(systemName: "trash.fill")
                        .font(.title2)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.red, .pink],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text("Delete")
                        .font(.title2)
                        .fontWeight(.semibold)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .background(
                    ZStack {
                        // Main background with glow effect
                        RoundedRectangle(cornerRadius: 18)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.black.opacity(0.8),
                                        Color.red.opacity(0.15),
                                        Color.black.opacity(0.9)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        
                        // Subtle inner glow
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.red.opacity(0.6),
                                        Color.pink.opacity(0.4),
                                        Color.red.opacity(0.3)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    }
                )
                .shadow(color: .red.opacity(0.3), radius: 8, x: 0, y: 4)
                .scaleEffect(1.0)
            }
            .buttonStyle(FuturisticButtonStyle())
            
            Button(action: toggleLikeMedia) {
                HStack(spacing: 8) {
                    Group {
                        if let currentMedia = currentMedia, isFileLiked(currentMedia.url) {
                            Image(systemName: "heart.slash.fill")
                                .font(.title2)
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.gray, .white],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        } else {
                            Image(systemName: "heart.fill")
                                .font(.title2)
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.cyan, .blue],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
                    
                    Text(currentMedia != nil && isFileLiked(currentMedia!.url) ? "Unlike" : "Like")
                        .font(.title2)
                        .fontWeight(.semibold)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .background(
                    ZStack {
                        // Main background with glow effect
                        RoundedRectangle(cornerRadius: 18)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.black.opacity(0.8),
                                        (currentMedia != nil && isFileLiked(currentMedia!.url) ? Color.gray : Color.cyan).opacity(0.15),
                                        Color.black.opacity(0.9)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        
                        // Subtle inner glow
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        (currentMedia != nil && isFileLiked(currentMedia!.url) ? Color.gray : Color.cyan).opacity(0.6),
                                        (currentMedia != nil && isFileLiked(currentMedia!.url) ? Color.white : Color.blue).opacity(0.4),
                                        (currentMedia != nil && isFileLiked(currentMedia!.url) ? Color.gray : Color.cyan).opacity(0.3)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    }
                )
                .shadow(color: (currentMedia != nil && isFileLiked(currentMedia!.url) ? Color.gray : Color.cyan).opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(FuturisticButtonStyle())
            
            Button(action: nextMedia) {
                Label("Next", systemImage: "chevron.right")
                    .font(.title2)
                    .fontWeight(.medium)
            }
            .disabled(currentIndex >= mediaFiles.count - 1)
            .buttonStyle(ModernButtonStyle(style: .secondary))
        }
    }
    
    // MARK: - Loading View
    private var loadingView: some View {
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
    
    // MARK: - Delete Confirmation Alert
    private var deleteConfirmationAlert: some View {
        Group {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                performDelete()
            }
        }
    }
    
    // MARK: - Helper Functions
    private func toggleVideoSize() {
        withAnimation(.smooth(duration: 0.4)) {
            videoSize = videoSize.next()
        }
    }
    
    private func showDeleteError(_ message: String) {
        errorMessage = message
        showErrorAlert = true
    }
    
    private func handleExternalVolumeDelete(_ media: MediaFile) {
        mediaToDeletePermanently = media
        showPermanentDeleteAlert = true
    }
    
    private func performPermanentDelete(_ media: MediaFile) {
        guard let index = mediaFiles.firstIndex(where: { $0.id == media.id }) else { return }
        
        do {
            try FileManager.default.removeItem(at: media.url)
            
            // Remove from array after successful deletion
            mediaFiles.remove(at: index)
            
            // Adjust current index if necessary
            if mediaFiles.isEmpty {
                currentIndex = 0
            } else if currentIndex >= mediaFiles.count {
                currentIndex = mediaFiles.count - 1
            } else if index <= currentIndex {
                // If we deleted a file before or at current index, adjust
                currentIndex = max(0, currentIndex - 1)
            }
            
            print("Successfully permanently deleted: \(media.name)")
            print("Remaining files: \(mediaFiles.count)")
            print("Current index: \(currentIndex)")
            
            // Force update the player for the new current media
            DispatchQueue.main.async {
                self.updatePlayer()
            }
            
        } catch {
            print("Failed to permanently delete file: \(error.localizedDescription)")
            showDeleteError("Failed to permanently delete file: \(error.localizedDescription)")
        }
    }
    
    private func updatePlayer() {
        // Cancel any pending player update
        playerUpdateTask?.cancel()
        
        // Stop and release the current player immediately
        currentPlayer?.pause()
        currentPlayer = nil
        
        // Debounce player updates to prevent double-playback
        playerUpdateTask = Task { @MainActor in
            // Small delay to batch multiple updates
            try? await Task.sleep(nanoseconds: 50_000_000) // 0.05 seconds
            
            guard !Task.isCancelled else { return }
            
            // Create new player for video files
            guard let currentMedia = currentMedia, currentMedia.type == .video else {
                return
            }
            
            let player = AVPlayer(url: currentMedia.url)
            currentPlayer = player
            
            // Auto-play the video immediately
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
            guard !Task.isCancelled else { return }
            
            player.play()
            print("Started playing: \(currentMedia.name)")
        }
    }
    
    private func selectFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.title = "Select Media Folder"
        
        if panel.runModal() == .OK, let url = panel.url {
            loadMediaFiles(from: url)
        }
    }
    
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, error in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            
            DispatchQueue.main.async {
                loadMediaFiles(from: url)
            }
        }
        return true
    }
    
    private func loadMediaFiles(from url: URL) {
        isLoading = true
        loadingProgress = 0.0
        loadingStatus = "Scanning folder..."
        // Reset root folder if this is a completely new folder hierarchy or first selection
        if rootFolderURL == nil || !url.path.hasPrefix(rootFolderURL!.path) {
            rootFolderURL = url
        }
        selectedFolderURL = url
        currentFolderURL = url
        
        // Stop and cleanup current player when loading new files
        currentPlayer?.pause()
        currentPlayer = nil
        
        DispatchQueue.global(qos: .userInitiated).async {
            let result = self.buildFolderStructureOptimized(rootURL: url, targetURL: url)
            
            DispatchQueue.main.async {
                self.mediaFiles = result.mediaFiles.sorted { $0.name < $1.name }
                self.folderStructure = result.folders.sorted { $0.name < $1.name }
                self.currentIndex = 0
                self.loadingProgress = 1.0
                self.loadingStatus = "Complete!"
                
                // Check if no media files were found
                if self.mediaFiles.isEmpty && self.folderStructure.isEmpty {
                    self.noMediaMessage = "No media files found in '\(url.lastPathComponent)'.\n\nThis folder contains no videos or images. Try selecting a different folder with media content."
                    self.showNoMediaAlert = true
                } else if self.mediaFiles.isEmpty {
                    self.noMediaMessage = "No media files found in '\(url.lastPathComponent)', but \(self.folderStructure.count) subfolder(s) contain media.\n\nNavigate through the subfolders in the sidebar to view media files."
                    self.showNoMediaAlert = true
                }
                
                // Brief delay to show completion
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.isLoading = false
                    self.loadingProgress = 0.0
                    self.loadingStatus = ""
                }
            }
        }
    }
    
    private func buildFolderStructure(rootURL: URL, targetURL: URL) -> (mediaFiles: [MediaFile], folders: [FolderItem]) {
        var allMediaFiles: [MediaFile] = []
        var directMediaFiles: [MediaFile] = []
        var folders: [FolderItem] = []
        
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], [])
        }
        
        var folderContents: [URL: [MediaFile]] = [:]
        var allFolderURLs: Set<URL> = []
        
        // First pass: collect all files and folders
        for case let fileURL as URL in enumerator {
            let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey])
            
            if resourceValues?.isDirectory == true {
                allFolderURLs.insert(fileURL)
            } else if let mediaFile = MediaFile(url: fileURL) {
                allMediaFiles.append(mediaFile)
                
                let parentURL = fileURL.deletingLastPathComponent()
                if folderContents[parentURL] == nil {
                    folderContents[parentURL] = []
                }
                folderContents[parentURL]?.append(mediaFile)
                
                // If file is in target directory, add to direct files
                if parentURL == targetURL {
                    directMediaFiles.append(mediaFile)
                }
            }
        }
        
        // Build hierarchical folder structure
        func buildFolderItem(for folderURL: URL) -> FolderItem {
            let directFiles = folderContents[folderURL] ?? []
            let childFolders = allFolderURLs
                .filter { $0.deletingLastPathComponent() == folderURL }
                .map { buildFolderItem(for: $0) }
                .sorted { $0.name < $1.name }
            
            let totalCount = directFiles.count + childFolders.reduce(0) { $0 + $1.totalMediaCount }
            
            return FolderItem(
                url: folderURL,
                name: folderURL.lastPathComponent,
                isFolder: true,
                mediaFiles: directFiles,
                subfolders: childFolders,
                mediaCount: directFiles.count,
                totalMediaCount: totalCount
            )
        }
        
        // Get direct child folders of target
        folders = allFolderURLs
            .filter { $0.deletingLastPathComponent() == targetURL }
            .map { buildFolderItem(for: $0) }
        
        return (directMediaFiles, folders)
    }
    
    private func buildFolderStructureOptimized(rootURL: URL, targetURL: URL) -> (mediaFiles: [MediaFile], folders: [FolderItem]) {
        var directMediaFiles: [MediaFile] = []
        var folders: [FolderItem] = []
        var processedCount = 0
        
        DispatchQueue.main.async {
            self.loadingStatus = "Counting files..."
        }
        
        // First pass: Quick count for progress
        guard let countEnumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return ([], [])
        }
        
        let totalCount = countEnumerator.allObjects.count
        
        DispatchQueue.main.async {
            self.loadingStatus = "Processing \(totalCount) items..."
        }
        
        // Second pass: Process efficiently with progress updates
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return ([], [])
        }
        
        var folderContents: [URL: [MediaFile]] = [:]
        var allFolderURLs: Set<URL> = []
        let batchSize = 50 // Update progress every 50 items
        
        for case let fileURL as URL in enumerator {
            processedCount += 1
            
            // Update progress in batches
            if processedCount % batchSize == 0 || processedCount == totalCount {
                let progress = Double(processedCount) / Double(totalCount) * 0.8 // Reserve 20% for final processing
                DispatchQueue.main.async {
                    self.loadingProgress = progress
                    self.loadingStatus = "Processed \(processedCount) of \(totalCount) items..."
                }
            }
            
            let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey])
            
            if resourceValues?.isDirectory == true {
                allFolderURLs.insert(fileURL)
            } else if let mediaFile = MediaFile(url: fileURL) {
                let parentURL = fileURL.deletingLastPathComponent()
                if folderContents[parentURL] == nil {
                    folderContents[parentURL] = []
                }
                folderContents[parentURL]?.append(mediaFile)
                
                // If file is in target directory, add to direct files
                if parentURL == targetURL {
                    directMediaFiles.append(mediaFile)
                }
            }
        }
        
        DispatchQueue.main.async {
            self.loadingProgress = 0.8
            self.loadingStatus = "Building folder structure..."
        }
        
        // Pre-build parent-child relationships for O(1) lookups
        var childrenLookup: [URL: [URL]] = [:]
        for folderURL in allFolderURLs {
            let parentURL = folderURL.deletingLastPathComponent()
            if childrenLookup[parentURL] == nil {
                childrenLookup[parentURL] = []
            }
            childrenLookup[parentURL]?.append(folderURL)
        }
        
        DispatchQueue.main.async {
            self.loadingProgress = 0.85
            self.loadingStatus = "Organizing folder hierarchy..."
        }
        
        // Build hierarchical folder structure (optimized with lookup table)
        func buildFolderItem(for folderURL: URL) -> FolderItem {
            let directFiles = folderContents[folderURL] ?? []
            let childURLs = childrenLookup[folderURL] ?? []
            let childFolders = childURLs
                .map { buildFolderItem(for: $0) }
                .sorted { $0.name < $1.name }
            
            let totalCount = directFiles.count + childFolders.reduce(0) { $0 + $1.totalMediaCount }
            
            return FolderItem(
                url: folderURL,
                name: folderURL.lastPathComponent,
                isFolder: true,
                mediaFiles: directFiles,
                subfolders: childFolders,
                mediaCount: directFiles.count,
                totalMediaCount: totalCount
            )
        }
        
        // Get direct child folders of target using optimized lookup
        let targetChildURLs = childrenLookup[targetURL] ?? []
        folders = targetChildURLs.map { buildFolderItem(for: $0) }
        
        DispatchQueue.main.async {
            self.loadingProgress = 1.0
            self.loadingStatus = "Complete!"
        }
        
        return (directMediaFiles, folders)
    }
    
    private func loadFolderMedia(_ folder: FolderItem) {
        loadMediaFiles(from: folder.url)
    }
    
    // Function to load a new root folder (resets navigation)
    private func loadNewRootFolder(from url: URL) {
        rootFolderURL = nil // Reset root so it gets set to the new URL
        loadMediaFiles(from: url)
    }
    
    private func getParentFolder(of url: URL) -> URL? {
        let parent = url.deletingLastPathComponent()
        
        // Don't go above the originally selected root folder
        guard let rootFolder = rootFolderURL,
              parent.path.hasPrefix(rootFolder.path) || parent == rootFolder,
              parent != url else {
            return nil
        }
        
        return parent
    }
    
    private func handleDelete() {
        if dontAskAgain {
            performDelete()
        } else {
            showDeleteConfirmation = true
        }
    }
    
    private func performDelete() {
        guard currentIndex < mediaFiles.count else { return }
        let mediaToDelete = mediaFiles[currentIndex]
        
        // Stop and cleanup current player before deleting
        currentPlayer?.pause()
        currentPlayer = nil
        
        do {
            // Try to move file to trash first
            try FileManager.default.trashItem(at: mediaToDelete.url, resultingItemURL: nil)
            
            // Remove from array after successful deletion
            mediaFiles.remove(at: currentIndex)
            
            // Adjust current index if necessary
            if mediaFiles.isEmpty {
                currentIndex = 0
            } else if currentIndex >= mediaFiles.count {
                currentIndex = mediaFiles.count - 1
            }
            
            print("Successfully moved to trash: \(mediaToDelete.name)")
            print("Remaining files: \(mediaFiles.count)")
            print("Current index: \(currentIndex)")
            
            // Force update the player for the new current media
            DispatchQueue.main.async {
                self.updatePlayer()
            }
            
        } catch let error as NSError {
            print("Trash error domain: \(error.domain), code: \(error.code)")
            print("Trash error description: \(error.localizedDescription)")
            
            // Handle case where volume doesn't have trash (external drives, etc.)
            // Check for various error conditions that indicate no trash support
            let isNoTrashError = error.localizedDescription.contains("doesn't have one") ||
                               error.localizedDescription.contains("trash") ||
                               error.code == NSFeatureUnsupportedError ||
                               error.domain == NSCocoaErrorDomain
            
            if isNoTrashError {
                // Ask user if they want to permanently delete
                DispatchQueue.main.async {
                    self.handleExternalVolumeDelete(mediaToDelete)
                }
            } else {
                print("Failed to move to trash: \(error.localizedDescription)")
                showDeleteError("Failed to delete file: \(error.localizedDescription)")
            }
        }
    }
    
    private func toggleLikeMedia() {
        // Toggle green tag on the current file
        if let currentMedia = currentMedia {
            if isFileLiked(currentMedia.url) {
                removeGreenTag(from: currentMedia.url)
            } else {
                addGreenTag(to: currentMedia.url)
            }
        }
        nextMedia()
    }
    
    private func addGreenTag(to url: URL) {
        do {
            var resourceValues = URLResourceValues()
            resourceValues.labelNumber = 2 // Green tag in Finder (0=none, 1=gray, 2=green, 3=purple, 4=blue, 5=yellow, 6=red, 7=orange)
            
            // Check if file exists and is accessible
            guard FileManager.default.fileExists(atPath: url.path) else {
                print("⚠️ File does not exist: \(url.path)")
                return
            }
            
            var mutableURL = url
            try mutableURL.setResourceValues(resourceValues)
            
            // Verify the tag was applied
            let verifyValues = try mutableURL.resourceValues(forKeys: [.labelNumberKey])
            if verifyValues.labelNumber == 2 {
                print("✅ Successfully added green tag to: \(url.lastPathComponent)")
            } else {
                print("⚠️ Tag may not have been applied correctly to: \(url.lastPathComponent)")
            }
        } catch {
            print("❌ Failed to add green tag to \(url.lastPathComponent): \(error.localizedDescription)")
            
            // Show user-friendly error for common issues
            if error.localizedDescription.contains("not permitted") {
                showDeleteError("Cannot tag file on this volume. External drives may not support Finder tags.")
            } else {
                showDeleteError("Failed to tag file: \(error.localizedDescription)")
            }
        }
    }
    
    private func isFileLiked(_ url: URL) -> Bool {
        do {
            let resourceValues = try url.resourceValues(forKeys: [.labelNumberKey])
            return resourceValues.labelNumber == 2 // Green tag = liked
        } catch {
            return false
        }
    }
    
    private func removeGreenTag(from url: URL) {
        do {
            var resourceValues = URLResourceValues()
            resourceValues.labelNumber = 0 // Remove tag (0 = none)
            
            guard FileManager.default.fileExists(atPath: url.path) else {
                print("⚠️ File does not exist: \(url.path)")
                return
            }
            
            var mutableURL = url
            try mutableURL.setResourceValues(resourceValues)
            
            // Verify the tag was removed
            let verifyValues = try mutableURL.resourceValues(forKeys: [.labelNumberKey])
            if verifyValues.labelNumber == 0 || verifyValues.labelNumber == nil {
                print("💔 Successfully removed like from: \(url.lastPathComponent)")
            } else {
                print("⚠️ Tag may not have been removed correctly from: \(url.lastPathComponent)")
            }
        } catch {
            print("❌ Failed to remove green tag from \(url.lastPathComponent): \(error.localizedDescription)")
            
            if error.localizedDescription.contains("not permitted") {
                showDeleteError("Cannot modify file tag on this volume. External drives may not support Finder tags.")
            } else {
                showDeleteError("Failed to modify file tag: \(error.localizedDescription)")
            }
        }
    }
    
    private func calculateTotalMediaCount(_ folders: [FolderItem]) -> Int {
        return folders.reduce(0) { total, folder in
            total + folder.totalMediaCount
        }
    }
    
    private func toggleFolderExpansion(_ folder: FolderItem) {
        if expandedFolders.contains(folder.url) {
            expandedFolders.remove(folder.url)
        } else {
            expandedFolders.insert(folder.url)
        }
    }
    
    private func selectMediaFile(_ mediaFile: MediaFile) {
        // If the file is in current folder, just navigate to it
        if let index = mediaFiles.firstIndex(where: { $0.id == mediaFile.id }) {
            currentIndex = index
            return
        }
        
        // Otherwise, load the parent folder and then navigate to the file
        let parentFolder = mediaFile.url.deletingLastPathComponent()
        loadMediaFiles(from: parentFolder)
        
        // Wait for loading to complete, then select the file
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let index = self.mediaFiles.firstIndex(where: { $0.url == mediaFile.url }) {
                self.currentIndex = index
            }
        }
    }
    
    private func nextMedia() {
        // Cancel any pending player updates and stop current player
        playerUpdateTask?.cancel()
        currentPlayer?.pause()
        
        if currentIndex < mediaFiles.count - 1 {
            currentIndex += 1
        }
    }
    
    private func previousMedia() {
        // Cancel any pending player updates and stop current player
        playerUpdateTask?.cancel()
        currentPlayer?.pause()
        
        if currentIndex > 0 {
            currentIndex -= 1
        }
    }
    
    private func handleKeyPress(_ keyPress: KeyPress) -> KeyPress.Result {
        guard !filteredMediaFiles.isEmpty else { return .ignored }
        
        switch keyPress.key {
        case .leftArrow:
            previousMedia()
            return .handled
        case .rightArrow:
            nextMedia()
            return .handled
        case .upArrow:
            previousMedia()
            return .handled
        case .downArrow:
            nextMedia()
            return .handled
        default:
            if keyPress.characters == "d" || keyPress.characters == "D" {
                handleDelete()
                return .handled
            } else if keyPress.characters == "l" || keyPress.characters == "L" {
                toggleLikeMedia()
                return .handled
            } else if keyPress.characters == " " {
                // Handle space bar for play/pause (only for videos)
                if let player = currentPlayer, currentMedia?.type == .video {
                    if player.timeControlStatus == .playing {
                        player.pause()
                    } else {
                        player.play()
                    }
                    return .handled
                }
                return .ignored
            } else if keyPress.characters == "t" || keyPress.characters == "T" {
                // Handle 't' key for toggling video size (like YouTube)
                guard currentMedia?.type == .video else { return .ignored }
                toggleVideoSize()
                return .handled
            }
            return .ignored
        }
    }
}

// MARK: - Futuristic Button Style
struct FuturisticButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Modern Button Style
struct ModernButtonStyle: ButtonStyle {
    enum Style {
        case primary, secondary, constructive, destructive
        
        var backgroundColor: Color {
            switch self {
            case .primary: return .accentColor
            case .secondary: return .clear
            case .constructive: return .green
            case .destructive: return .red
            }
        }
        
        var foregroundColor: Color {
            switch self {
            case .primary, .constructive, .destructive: return .white
            case .secondary: return .white
            }
        }
    }
    
    let style: Style
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(style.backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.ultraThinMaterial.opacity(style == .secondary ? 1 : 0))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(.white.opacity(0.2), lineWidth: 1)
                    )
            )
            .foregroundColor(style.foregroundColor)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.3), value: configuration.isPressed)
    }
}

struct FolderRowView: View {
    let item: FolderItem
    let level: Int
    let isSelected: Bool
    let isCurrentlyViewing: Bool
    let onSelect: (FolderItem) -> Void
    let onToggleExpand: (FolderItem) -> Void
    let onFileSelect: (MediaFile) -> Void
    
    var body: some View {
        HStack(spacing: 4) {
            // Indentation for nested folders
            if level > 0 {
                Rectangle()
                    .fill(Color.clear)
                    .frame(width: CGFloat(level * 16))
            }
            
            // Expand/collapse button for folders with subfolders
            if item.isFolder && (!item.subfolders.isEmpty || !item.mediaFiles.isEmpty) {
                Button(action: { onToggleExpand(item) }) {
                    Image(systemName: item.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.6))
                        .frame(width: 12)
                }
                .buttonStyle(.plain)
            } else {
                Rectangle()
                    .fill(Color.clear)
                    .frame(width: 12)
            }
            
            // Main folder button
            Button(action: { onSelect(item) }) {
                HStack(spacing: 6) {
                    // Folder icon
                    Image(systemName: item.systemImage)
                        .font(.caption)
                        .foregroundColor(isCurrentlyViewing ? .accentColor : .white.opacity(0.8))
                        .frame(width: 16)
                    
                    // Folder name and count
                    Text(item.displayName)
                        .font(.caption)
                        .foregroundColor(isCurrentlyViewing ? .white : .white.opacity(0.9))
                        .fontWeight(isCurrentlyViewing ? .medium : .regular)
                        .lineLimit(1)
                    
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isCurrentlyViewing ? .white.opacity(0.15) : .clear)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
    }
}

struct FolderTreeView: View {
    let folder: FolderItem
    let level: Int
    let currentFolderURL: URL?
    let expandedFolders: Set<URL>
    let showFavoritesOnly: Bool
    let onFolderSelect: (FolderItem) -> Void
    let onToggleExpand: (FolderItem) -> Void
    let onFileSelect: (MediaFile) -> Void
    
    private var isExpanded: Bool {
        expandedFolders.contains(folder.url)
    }
    
    private func isFileLiked(_ url: URL) -> Bool {
        do {
            let resourceValues = try url.resourceValues(forKeys: [.labelNumberKey])
            return resourceValues.labelNumber == 2 // Green tag = liked
        } catch {
            return false
        }
    }
    
    private var folderWithExpansion: FolderItem {
        FolderItem(
            url: folder.url,
            name: folder.name,
            isFolder: folder.isFolder,
            mediaFiles: folder.mediaFiles,
            subfolders: folder.subfolders,
            mediaCount: folder.mediaCount,
            totalMediaCount: folder.totalMediaCount,
            isExpanded: isExpanded
        )
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Folder row
            FolderRowView(
                item: folderWithExpansion,
                level: level,
                isSelected: false,
                isCurrentlyViewing: currentFolderURL == folder.url,
                onSelect: onFolderSelect,
                onToggleExpand: onToggleExpand,
                onFileSelect: onFileSelect
            )
            
            // Expanded content
            if isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    // Media files in this folder (filtered by favorites if needed)
                    ForEach(showFavoritesOnly ? folder.mediaFiles.filter { isFileLiked($0.url) } : folder.mediaFiles, id: \.id) { mediaFile in
                        MediaFileRowView(
                            mediaFile: mediaFile,
                            level: level + 1,
                            isSelected: false, // TODO: Check if this file is currently selected
                            onSelect: onFileSelect
                        )
                    }
                    
                    // Subfolders
                    ForEach(folder.subfolders, id: \.id) { subfolder in
                        FolderTreeView(
                            folder: subfolder,
                            level: level + 1,
                            currentFolderURL: currentFolderURL,
                            expandedFolders: expandedFolders,
                            showFavoritesOnly: showFavoritesOnly,
                            onFolderSelect: onFolderSelect,
                            onToggleExpand: onToggleExpand,
                            onFileSelect: onFileSelect
                        )
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
    }
}

struct MediaFileRowView: View {
    let mediaFile: MediaFile
    let level: Int
    let isSelected: Bool
    let onSelect: (MediaFile) -> Void
    
    // Helper function to check if file is liked (has green Finder tag)
    private func isFileLiked() -> Bool {
        do {
            let resourceValues = try mediaFile.url.resourceValues(forKeys: [.labelNumberKey])
            return resourceValues.labelNumber == 2 // Green tag = liked
        } catch {
            return false
        }
    }
    
    var body: some View {
        Button(action: { onSelect(mediaFile) }) {
            HStack(spacing: 6) {
                // Indentation
                Rectangle()
                    .fill(Color.clear)
                    .frame(width: CGFloat(level * 16 + 16)) // Extra space for file indentation
                
                // File icon
                Image(systemName: mediaFile.type.systemImage)
                    .font(.caption2)
                    .foregroundColor(isSelected ? .accentColor : .white.opacity(0.6))
                    .frame(width: 14)
                
                // File name
                Text(mediaFile.name)
                    .font(.caption2)
                    .foregroundColor(isSelected ? .white : .white.opacity(0.8))
                    .fontWeight(isSelected ? .medium : .regular)
                    .lineLimit(1)
                
                // Heart symbol for liked files
                if isFileLiked() {
                    Image(systemName: "heart.fill")
                        .font(.caption2)
                        .foregroundColor(.red)
                        .frame(width: 12)
                }
                
                Spacer()
                
                // File size
                Text(mediaFile.formattedSize)
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .fill(isSelected ? .white.opacity(0.1) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ContentView()
}
