import SwiftUI
import AVKit
import AVFoundation
import UniformTypeIdentifiers

// MARK: - Models and Enums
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

enum SortOption: String, CaseIterable {
    case name = "Name"
    case size = "Size" 
    case createdDate = "Created"
    
    var systemImage: String {
        switch self {
        case .name: return "textformat.abc"
        case .size: return "externaldrive.fill"
        case .createdDate: return "calendar"
        }
    }
}

enum SortOrder: String, CaseIterable {
    case ascending = "Ascending"
    case descending = "Descending"
    
    var displayName: String {
        switch self {
        case .ascending: return "Asc"
        case .descending: return "Desc"
        }
    }
    
    var systemImage: String {
        switch self {
        case .ascending: return "chevron.up"
        case .descending: return "chevron.down"
        }
    }
}

enum VideoSize: CaseIterable {
    case compact, large
    
    var maxHeight: CGFloat {
        switch self {
        case .compact: return 400
        case .large: return 700
        }
    }
    
    var maxWidth: CGFloat {
        switch self {
        case .compact: return 711  // 16:9 ratio for 400 height
        case .large: return 1244   // 16:9 ratio for 700 height
        }
    }
    
    var displayName: String {
        switch self {
        case .compact: return "Compact"
        case .large: return "Large"
        }
    }
    
    var systemImage: String {
        switch self {
        case .compact: return "rectangle.compress.vertical"
        case .large: return "rectangle.expand.vertical"
        }
    }
    
    func next() -> VideoSize {
        switch self {
        case .compact: return .large
        case .large: return .compact
        }
    }
}

// MARK: - Button Style
struct MacOSButtonStyle: ButtonStyle {
    enum Style {
        case primary, secondary, constructive, destructive
        
        var backgroundColor: Color {
            switch self {
            case .primary: return Color(NSColor.controlAccentColor)
            case .secondary: return Color(NSColor.controlBackgroundColor)
            case .constructive: return Color(NSColor.systemGreen)
            case .destructive: return Color(NSColor.systemRed)
            }
        }
        
        var foregroundColor: Color {
            switch self {
            case .primary: return Color(NSColor.alternateSelectedControlTextColor)
            case .secondary: return Color(NSColor.controlTextColor)
            case .constructive, .destructive: return .white
            }
        }
        
        var pressedBackgroundColor: Color {
            switch self {
            case .primary: return Color(NSColor.controlAccentColor).opacity(0.8)
            case .secondary: return Color(NSColor.controlBackgroundColor).opacity(0.6)
            case .constructive: return Color(NSColor.systemGreen).opacity(0.8)
            case .destructive: return Color(NSColor.systemRed).opacity(0.8)
            }
        }
    }
    
    let style: Style
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(configuration.isPressed ? style.pressedBackgroundColor : style.backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
                    )
            )
            .foregroundColor(style.foregroundColor)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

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

struct ContentView: View {
    // MARK: - Media State
    @State private var mediaFiles: [MediaFile] = []
    @State private var currentIndex: Int = 0
    @State private var currentPlayer: AVPlayer?
    @State private var playerUpdateTask: Task<Void, Never>?
    
    // MARK: - UI State
    @State private var videoSize: VideoSize = .compact
    @State private var showSidebar = true
    @State private var sidebarWidth: CGFloat = 280
    @State private var dragOver = false
    
    // MARK: - Navigation State
    @State private var selectedFolderURL: URL?
    @State private var rootFolderURL: URL? // Keep track of original root selection
    @State private var currentFolderURL: URL?
    @State private var folderStructure: [FolderItem] = []
    @State private var expandedFolders: Set<URL> = []
    
    // MARK: - Loading State
    @State private var isLoading = false
    @State private var loadingProgress: Double = 0.0
    @State private var loadingStatus: String = ""
    @State private var fileLoadingTask: Task<Void, Never>?
    @State private var loadedFileCount = 0
    @State private var hasMoreFiles = false
    @State private var isAutoLoading = false
    
    // MARK: - Filter/Sort State
    @State private var showFavoritesOnly = false
    @State private var sortBy: SortOption = .name
    @State private var sortOrder: SortOrder = .ascending
    @State private var selectedColorLabel: Int = 2 // Default to green
    
    // MARK: - Alert State
    @State private var showDeleteConfirmation = false
    @State private var dontAskAgain = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var showPermanentDeleteAlert = false
    @State private var mediaToDeletePermanently: MediaFile?
    @State private var showNoMediaAlert = false
    @State private var noMediaMessage = ""
    @State private var showSettings = false
    
    // Performance settings
    private let batchSize = 100
    private let maxInitialFiles = 1000
    private let maxFilesPerFolder = 500
    
    private var filteredMediaFiles: [MediaFile] {
        let files = showFavoritesOnly ? mediaFiles.filter { isFileLiked($0.url) } : mediaFiles
        return sortMediaFiles(files)
    }
    
    private var currentMedia: MediaFile? {
        guard currentIndex < filteredMediaFiles.count else { return nil }
        return filteredMediaFiles[currentIndex]
    }
    
    private var totalSize: String {
        let total = mediaFiles.reduce(0) { $0 + $1.size }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }
    
    // Responsive sidebar width that matches video player size
    private var responsiveSidebarWidth: CGFloat {
        // Always respect the user's manual resize choice
        // The resize handle itself applies the constraints
        return sidebarWidth
    }
    
    // Responsive content width that matches video player layout
    private var responsiveContentWidth: CGFloat {
        guard !mediaFiles.isEmpty, currentMedia != nil else {
            return .infinity
        }
        
        switch videoSize {
        case .compact:
            // In compact mode, constrain content width to match video player
            return videoSize.maxWidth + 60 // Add padding space
        case .large:
            // Use full available width for large video mode
            return .infinity
        }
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
                            .frame(width: responsiveSidebarWidth)
                            .transition(.move(edge: .leading))
                            .animation(.smooth(duration: 0.3), value: responsiveSidebarWidth)
                        
                        SidebarResizeHandle(sidebarWidth: $sidebarWidth, videoSize: videoSize)
                    }
                    
                    mainContentView
                        .frame(maxWidth: .infinity)
                }
                .clipped() // Ensure clean edges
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
        .sheet(isPresented: $showSettings) {
            SettingsView(selectedColorLabel: $selectedColorLabel)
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
        .onChange(of: sortBy) { oldValue, newValue in
            // Reset to first item when changing sort
            currentIndex = 0
            updatePlayer()
        }
        .onChange(of: sortOrder) { oldValue, newValue in
            // Reset to first item when changing sort order
            currentIndex = 0
            updatePlayer()
        }
        .onAppear {
            updatePlayer()
        }
        .onDisappear {
            // Clean up player when view disappears
            playerUpdateTask?.cancel()
            fileLoadingTask?.cancel()
            currentPlayer?.pause()
            currentPlayer = nil
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                
                // Settings button
                Button(action: { showSettings.toggle() }) {
                    Image(systemName: "gear")
                        .font(.title3)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundColor(.white)
                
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
        .padding(.top, 20)
        .padding(.bottom, 16)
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
            // Header at top - always full width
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
            .padding(.horizontal, 30)
            .padding(.top, 12) // Reduced top padding to connect with header
            .padding(.bottom, 30)
            .frame(maxWidth: responsiveContentWidth, maxHeight: .infinity)
        }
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
                .padding(.top, 20)
                .padding(.bottom, 12)
                
                // Sort controls and favorites filter
                VStack(spacing: 6) {
                    // Sort controls row
                    HStack(spacing: 6) {
                        Text("Sort:")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        
                        // Sort by picker
                        Menu {
                            Picker("Sort By", selection: $sortBy) {
                                ForEach(SortOption.allCases, id: \.self) { option in
                                    Label(option.rawValue, systemImage: option.systemImage)
                                        .tag(option)
                                }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: sortBy.systemImage)
                                    .font(.caption2)
                                Text(sortBy.rawValue)
                                    .font(.caption2)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.white)
                        
                        // Sort order toggle
                        Button(action: {
                            sortOrder = sortOrder == .ascending ? .descending : .ascending
                        }) {
                            Text(sortOrder.displayName)
                                .font(.caption2)
                                .fontWeight(.medium)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.white)
                        
                        Spacer()
                    }
                    
                    // Favorites filter row
                    HStack(spacing: 6) {
                        Text("Filter:")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        
                        Button(action: { showFavoritesOnly.toggle() }) {
                            HStack(spacing: 3) {
                                Image(systemName: showFavoritesOnly ? "heart.fill" : "heart")
                                    .font(.caption2)
                                Text(showFavoritesOnly ? "Favorites" : "All Files")
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(showFavoritesOnly ? .red : .white)
                        
                        Spacer()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                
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
                    .padding(.bottom, 4)
                }
            }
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
            )
            
            // File/Folder content area
            ScrollViewReader { scrollProxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
                        if let selectedFolder = selectedFolderURL {
                            // Root folder - always visible
                            Group {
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
                            }
                            
                            // PRIORITIZE FILES FIRST - Root level media files
                            if !mediaFiles.isEmpty {
                                let sortedFiles = sortMediaFiles(showFavoritesOnly ? mediaFiles.filter { isFileLiked($0.url) } : mediaFiles)
                                LazyVStack(alignment: .leading, spacing: 0) {
                                    ForEach(sortedFiles, id: \.id) { mediaFile in
                                        MediaFileRowView(
                                            mediaFile: mediaFile,
                                            level: 1,
                                            isSelected: mediaFile.id == currentMedia?.id,
                                            selectedColorLabel: selectedColorLabel,
                                            onSelect: selectMediaFile
                                        )
                                    }
                                    
                                    // Load more files button if there are more
                                    if hasMoreFiles {
                                        VStack(spacing: 8) {
                                            Button(action: loadMoreFiles) {
                                                HStack(spacing: 6) {
                                                    Image(systemName: "plus.circle")
                                                        .font(.caption2)
                                                    Text("Load More (\(loadedFileCount) loaded)")
                                                        .font(.caption2)
                                                    Spacer()
                                                }
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 4)
                                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 4))
                                            }
                                            .buttonStyle(.plain)
                                            .foregroundColor(.secondary)
                                            .padding(.horizontal, 16)
                                            
                                            if isAutoLoading {
                                                HStack {
                                                    ProgressView()
                                                        .scaleEffect(0.7)
                                                        .tint(.accentColor)
                                                    Text("Loading more files...")
                                                        .font(.caption2)
                                                        .foregroundColor(.secondary)
                                                    Spacer()
                                                }
                                                .padding(.horizontal, 16)
                                                .padding(.vertical, 8)
                                            }
                                        }
                                    }
                                }
                            }
                            
                            // DIRECTORIES AFTER FILES - Recursive folder structure
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(folderStructure, id: \.id) { folder in
                                    FolderTreeView(
                                        folder: folder,
                                        level: 1,
                                        currentFolderURL: currentFolderURL,
                                        expandedFolders: expandedFolders,
                                        showFavoritesOnly: showFavoritesOnly,
                                        sortBy: sortBy,
                                        sortOrder: sortOrder,
                                        selectedColorLabel: selectedColorLabel,
                                        onFolderSelect: loadFolderMedia,
                                        onToggleExpand: toggleFolderExpansion,
                                        onFileSelect: selectMediaFile
                                    )
                                }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .background(.ultraThinMaterial.opacity(0.5))
        }
        .background(.clear)
        .overlay(
            Rectangle()
                .frame(width: 1)
                .foregroundColor(.white.opacity(0.15)),
            alignment: .trailing
        )
    }
    
    // MARK: - Media Display View
    private var mediaDisplayView: some View {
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
                    VStack(spacing: 2) {
                        HStack {
                            Group {
                                if currentMedia.type == .video {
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
    
    // MARK: - Controls View
    private var controlsView: some View {
        HStack(spacing: 12) {
            Button(action: previousMedia) {
                Label("Previous", systemImage: "chevron.left")
                    .font(.system(size: 14, weight: .medium))
            }
            .disabled(currentIndex <= 0)
            .buttonStyle(MacOSButtonStyle(style: .secondary))
            
            Button(action: { handleDelete() }) {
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
    private func sortMediaFiles(_ files: [MediaFile]) -> [MediaFile] {
        let sortedFiles: [MediaFile]
        
        switch sortBy {
        case .name:
            sortedFiles = files.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .size:
            sortedFiles = files.sorted { $0.size < $1.size }
        case .createdDate:
            sortedFiles = files.sorted { file1, file2 in
                // Handle nil creation dates by putting them at the end
                guard let date1 = file1.creationDate else { return false }
                guard let date2 = file2.creationDate else { return true }
                return date1 < date2
            }
        }
        
        return sortOrder == .ascending ? sortedFiles : sortedFiles.reversed()
    }
    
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
        // Cancel any previous loading task
        fileLoadingTask?.cancel()
        
        isLoading = true
        loadingProgress = 0.0
        loadingStatus = "Scanning folder..."
        loadedFileCount = 0
        hasMoreFiles = false
        isAutoLoading = false
        
        // Reset root folder if this is a completely new folder hierarchy or first selection
        if rootFolderURL == nil || !url.path.hasPrefix(rootFolderURL!.path) {
            rootFolderURL = url
        }
        selectedFolderURL = url
        currentFolderURL = url
        
        // Stop and cleanup current player when loading new files
        currentPlayer?.pause()
        currentPlayer = nil
        
        // Use Task for proper cancellation support
        fileLoadingTask = Task {
            do {
                let result = buildFolderStructureOptimized(rootURL: url, targetURL: url)
                
                // Update hasMoreFiles from the result
                self.hasMoreFiles = result.hasMore
                
                // Check if task was cancelled
                try Task.checkCancellation()
                
                await MainActor.run {
                    self.mediaFiles = result.mediaFiles
                    self.folderStructure = result.folders.sorted { $0.name < $1.name }
                    self.currentIndex = 0
                    self.hasMoreFiles = result.hasMore
                    
                    // Check if no media files were found
                    if self.mediaFiles.isEmpty && self.folderStructure.isEmpty {
                        self.noMediaMessage = "No media files found in '\(url.lastPathComponent)'.\n\nThis folder contains no videos or images. Try selecting a different folder with media content."
                        self.showNoMediaAlert = true
                    } else if self.mediaFiles.isEmpty {
                        self.noMediaMessage = "No media files found in '\(url.lastPathComponent)', but \(self.folderStructure.count) subfolder(s) contain media.\n\nNavigate through the subfolders in the sidebar to view media files."
                        self.showNoMediaAlert = true
                    }
                    
                    // Automatically load more files if we're navigating and there are more to load
                    if self.hasMoreFiles && !self.mediaFiles.isEmpty {
                        Task {
                            try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                            await MainActor.run {
                                self.loadMoreFiles()
                            }
                        }
                    }
                    
                    // Brief delay to show completion
                    Task {
                        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
                        await MainActor.run {
                            self.isLoading = false
                            self.loadingProgress = 0.0
                            self.loadingStatus = ""
                        }
                    }
                }
            } catch is CancellationError {
                // Task was cancelled - clean up
                await MainActor.run {
                    self.isLoading = false
                    self.loadingProgress = 0.0
                    self.loadingStatus = ""
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                    self.errorMessage = "Failed to load files: \(error.localizedDescription)"
                    self.showErrorAlert = true
                }
            }
        }
    }
    
    private func loadMoreFiles() {
        guard hasMoreFiles, let currentFolder = currentFolderURL else { return }
        
        Task {
            await MainActor.run {
                self.isLoading = true
                self.loadingStatus = "Loading more files..."
            }
            
            // Continue loading from where we left off
            let additionalResult = buildFolderStructureOptimized(
                rootURL: currentFolder, 
                targetURL: currentFolder,
                skipCount: loadedFileCount,
                loadMore: true
            )
            
            await MainActor.run {
                // Append new files to existing ones
                let existingFileIds = Set(self.mediaFiles.map { $0.id })
                let newFiles = additionalResult.mediaFiles.filter { !existingFileIds.contains($0.id) }
                self.mediaFiles.append(contentsOf: newFiles)
                
                // Update loading stats
                self.loadedFileCount += newFiles.count
                self.hasMoreFiles = additionalResult.hasMore
                
                self.isLoading = false
                self.loadingStatus = ""
            }
        }
    }
    
    private func autoLoadMoreFiles() {
        guard hasMoreFiles, let currentFolder = currentFolderURL, !isAutoLoading else { return }
        
        Task {
            await MainActor.run {
                self.isAutoLoading = true
            }
            
            // Small delay to prevent too aggressive loading
            try? await Task.sleep(nanoseconds: 300_000_000) // 0.3 seconds
            
            // Continue loading from where we left off
            let additionalResult = buildFolderStructureOptimized(
                rootURL: currentFolder, 
                targetURL: currentFolder,
                skipCount: loadedFileCount,
                loadMore: true
            )
            
            await MainActor.run {
                // Append new files to existing ones
                let existingFileIds = Set(self.mediaFiles.map { $0.id })
                let newFiles = additionalResult.mediaFiles.filter { !existingFileIds.contains($0.id) }
                self.mediaFiles.append(contentsOf: newFiles)
                
                // Update loading stats
                self.loadedFileCount += newFiles.count
                self.hasMoreFiles = additionalResult.hasMore
                
                self.isAutoLoading = false
                
                print("Auto-loaded \(newFiles.count) more files. Total: \(self.mediaFiles.count), Has more: \(self.hasMoreFiles)")
            }
        }
    }
    
    private func buildFolderStructure(rootURL: URL, targetURL: URL) -> (mediaFiles: [MediaFile], folders: [FolderItem], hasMore: Bool) {
        var allMediaFiles: [MediaFile] = []
        var directMediaFiles: [MediaFile] = []
        var folders: [FolderItem] = []
        
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return ([], [], false)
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
        
        return (directMediaFiles, folders, false)
    }
    
    private func buildFolderStructureOptimized(rootURL: URL, targetURL: URL, skipCount: Int = 0, loadMore: Bool = false) -> (mediaFiles: [MediaFile], folders: [FolderItem], hasMore: Bool) {
        var directMediaFiles: [MediaFile] = []
        var processedCount = 0
        
        DispatchQueue.main.async {
            self.loadingStatus = "Loading files..."
        }
        
        // Single pass with limits - no double enumeration
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .fileSizeKey, .creationDateKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return ([], [], false)
        }
        
        var folderContents: [URL: [MediaFile]] = [:]
        var allFolderURLs: Set<URL> = []
        var estimatedTotal = 0
        
        // Process files in batches with limits
        var skippedCount = 0
        var actuallyLoaded = 0
        var foundMoreFiles = false
        
        for case let fileURL as URL in enumerator {
            processedCount += 1
            estimatedTotal += 1
            
            // Skip files if we're loading more and haven't reached our skip point
            if loadMore && skippedCount < skipCount {
                skippedCount += 1
                continue
            }
            
            // Update progress periodically (but don't block)
            if processedCount % batchSize == 0 {
                let progress = min(0.8, Double(processedCount) / Double(maxInitialFiles + skipCount))
                DispatchQueue.main.async {
                    self.loadingProgress = progress
                    self.loadingStatus = "Loading... \(actuallyLoaded) new items"
                }
            }
            
            // Early exit if we've loaded enough files for initial display
            let loadLimit = loadMore ? maxInitialFiles : maxInitialFiles
            if actuallyLoaded >= loadLimit {
                foundMoreFiles = true
                break
            }
            
            guard let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey]) else {
                continue
            }
            
            if resourceValues.isDirectory == true {
                // Only track folders if not loading more files (to avoid duplicates)
                if !loadMore {
                    allFolderURLs.insert(fileURL)
                }
            } else if MediaFile.isMediaFile(url: fileURL) {
                // Only create MediaFile objects for files we actually need
                let parentURL = fileURL.deletingLastPathComponent()
                
                // Create the media file and increment our counter
                if let mediaFile = MediaFile(url: fileURL) {
                    actuallyLoaded += 1
                    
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
        }
        
        // Update loaded file count
        if loadMore {
            loadedFileCount += actuallyLoaded
        } else {
            loadedFileCount = actuallyLoaded
        }
        
        DispatchQueue.main.async {
            self.loadingProgress = 0.9
            self.loadingStatus = "Building structure..."
        }
        
        // Optimized folder structure building (only for initial load)
        let folders = loadMore ? [] : buildFolderHierarchy(allFolderURLs: allFolderURLs, folderContents: folderContents, targetURL: targetURL)
        
        DispatchQueue.main.async {
            self.loadingProgress = 1.0
            if loadMore {
                self.loadingStatus = foundMoreFiles ? "Loaded \(actuallyLoaded) more files" : "All files loaded"
            } else {
                self.loadingStatus = foundMoreFiles ? "Loaded \(actuallyLoaded) files (more available)" : "Complete!"
            }
        }
        
        return (directMediaFiles, folders, foundMoreFiles)
    }
    
    private func buildFolderHierarchy(allFolderURLs: Set<URL>, folderContents: [URL: [MediaFile]], targetURL: URL) -> [FolderItem] {
        // Pre-build parent-child relationships for O(1) lookups
        var childrenLookup: [URL: [URL]] = [:]
        for folderURL in allFolderURLs {
            let parentURL = folderURL.deletingLastPathComponent()
            if childrenLookup[parentURL] == nil {
                childrenLookup[parentURL] = []
            }
            childrenLookup[parentURL]?.append(folderURL)
        }
        
        // Recursive folder building with memoization
        var folderCache: [URL: FolderItem] = [:]
        
        func buildFolderItem(for folderURL: URL) -> FolderItem {
            if let cached = folderCache[folderURL] {
                return cached
            }
            
            let directFiles = folderContents[folderURL] ?? []
            let childURLs = childrenLookup[folderURL] ?? []
            let childFolders = childURLs
                .map { buildFolderItem(for: $0) }
                .sorted { $0.name < $1.name }
            
            let totalCount = directFiles.count + childFolders.reduce(0) { $0 + $1.totalMediaCount }
            
            let folderItem = FolderItem(
                url: folderURL,
                name: folderURL.lastPathComponent,
                isFolder: true,
                mediaFiles: directFiles,
                subfolders: childFolders,
                mediaCount: directFiles.count,
                totalMediaCount: totalCount
            )
            
            folderCache[folderURL] = folderItem
            return folderItem
        }
        
        // Get direct child folders of target
        let targetChildURLs = childrenLookup[targetURL] ?? []
        return targetChildURLs.map { buildFolderItem(for: $0) }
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
            resourceValues.labelNumber = selectedColorLabel
            
            // Check if file exists and is accessible
            guard FileManager.default.fileExists(atPath: url.path) else {
                print("⚠️ File does not exist: \(url.path)")
                return
            }
            
            var mutableURL = url
            try mutableURL.setResourceValues(resourceValues)
            
            // Verify the tag was applied
            let verifyValues = try mutableURL.resourceValues(forKeys: [.labelNumberKey])
            if verifyValues.labelNumber == selectedColorLabel {
                print("✅ Successfully added color tag to: \(url.lastPathComponent)")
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
            return resourceValues.labelNumber == selectedColorLabel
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
        // If the file is in current folder, find its index in the filtered/sorted array
        if let index = filteredMediaFiles.firstIndex(where: { $0.id == mediaFile.id }) {
            currentIndex = index
            return
        }
        
        // Otherwise, load the parent folder and then navigate to the file
        let parentFolder = mediaFile.url.deletingLastPathComponent()
        loadMediaFiles(from: parentFolder)
        
        // Wait for loading to complete, then select the file
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let index = self.filteredMediaFiles.firstIndex(where: { $0.url == mediaFile.url }) {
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
            // If we have a video player, seek backward by 10 seconds
            if let player = currentPlayer, currentMedia?.type == .video {
                seekVideo(player: player, by: -10)
                return .handled
            } else {
                // Otherwise, navigate to previous media
                previousMedia()
                return .handled
            }
        case .rightArrow:
            // If we have a video player, seek forward by 10 seconds
            if let player = currentPlayer, currentMedia?.type == .video {
                seekVideo(player: player, by: 10)
                return .handled
            } else {
                // Otherwise, navigate to next media
                nextMedia()
                return .handled
            }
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
    
    private func seekVideo(player: AVPlayer, by seconds: Double) {
        let currentTime = player.currentTime()
        let newTime = CMTimeAdd(currentTime, CMTimeMakeWithSeconds(seconds, preferredTimescale: 1))
        
        // Ensure we don't seek beyond the video duration or before the start
        if let duration = player.currentItem?.duration, duration.isValid {
            let clampedTime = CMTimeClampToRange(newTime, range: CMTimeRange(start: .zero, duration: duration))
            player.seek(to: clampedTime)
        } else {
            // If duration is not available, just seek to the new time
            let clampedTime = CMTimeMaximum(newTime, .zero)
            player.seek(to: clampedTime)
        }
        
        print("Seeked video by \(seconds) seconds")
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
        GeometryReader { geometry in
            let availableWidth = geometry.size.width
            let isNarrow = availableWidth < 300
            let indentWidth = isNarrow ? max(0, CGFloat(level * 8)) : CGFloat(level * 16)
            
            HStack(spacing: isNarrow ? 2 : 4) {
                // Indentation for nested folders
                if level > 0 {
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: indentWidth)
                }
                
                // Expand/collapse button for folders with subfolders
                if item.isFolder && (!item.subfolders.isEmpty || !item.mediaFiles.isEmpty) {
                    Button(action: { onToggleExpand(item) }) {
                        Image(systemName: item.isExpanded ? "chevron.down" : "chevron.right")
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.6))
                            .frame(width: isNarrow ? 8 : 12)
                    }
                    .buttonStyle(.plain)
                } else {
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: isNarrow ? 8 : 12)
                }
                
                // Main folder button
                Button(action: { onSelect(item) }) {
                    HStack(spacing: isNarrow ? 3 : 6) {
                        // Folder icon (hide when very narrow)
                        if !isNarrow || availableWidth > 260 {
                            Image(systemName: item.systemImage)
                                .font(.caption)
                                .foregroundColor(isCurrentlyViewing ? .accentColor : .white.opacity(0.8))
                                .frame(width: isNarrow ? 12 : 16)
                        }
                        
                        // Folder name and count
                        Text(item.displayName)
                            .font(isNarrow ? .caption2 : .caption)
                            .foregroundColor(isCurrentlyViewing ? .white : .white.opacity(0.9))
                            .fontWeight(isCurrentlyViewing ? .medium : .regular)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, isNarrow ? 4 : 8)
                    .padding(.vertical, isNarrow ? 2 : 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(isCurrentlyViewing ? .white.opacity(0.15) : .clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, isNarrow ? 4 : 8)
            .padding(.vertical, 2)
        }
        .frame(height: 24)
    }
}

struct FolderTreeView: View {
    let folder: FolderItem
    let level: Int
    let currentFolderURL: URL?
    let expandedFolders: Set<URL>
    let showFavoritesOnly: Bool
    let sortBy: SortOption
    let sortOrder: SortOrder
    let selectedColorLabel: Int
    let onFolderSelect: (FolderItem) -> Void
    let onToggleExpand: (FolderItem) -> Void
    let onFileSelect: (MediaFile) -> Void
    
    private var isExpanded: Bool {
        expandedFolders.contains(folder.url)
    }
    
    private func isFileLiked(_ url: URL) -> Bool {
        do {
            let resourceValues = try url.resourceValues(forKeys: [.labelNumberKey])
            return resourceValues.labelNumber == selectedColorLabel
        } catch {
            return false
        }
    }
    
    private func sortMediaFiles(_ files: [MediaFile]) -> [MediaFile] {
        let sortedFiles: [MediaFile]
        
        switch sortBy {
        case .name:
            sortedFiles = files.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .size:
            sortedFiles = files.sorted { $0.size < $1.size }
        case .createdDate:
            sortedFiles = files.sorted { file1, file2 in
                // Handle nil creation dates by putting them at the end
                guard let date1 = file1.creationDate else { return false }
                guard let date2 = file2.creationDate else { return true }
                return date1 < date2
            }
        }
        
        return sortOrder == .ascending ? sortedFiles : sortedFiles.reversed()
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
            
            // Expanded content - lazy loaded for performance
            if isExpanded {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // PRIORITIZE FILES FIRST - Media files in this folder (filtered by favorites if needed)
                    let filteredFiles = showFavoritesOnly ? folder.mediaFiles.filter { isFileLiked($0.url) } : folder.mediaFiles
                    let sortedFiles = sortMediaFiles(filteredFiles)
                    ForEach(sortedFiles, id: \.id) { mediaFile in
                        MediaFileRowView(
                            mediaFile: mediaFile,
                            level: level + 1,
                            isSelected: false, // TODO: Check if this file is currently selected
                            selectedColorLabel: selectedColorLabel,
                            onSelect: onFileSelect
                        )
                    }
                    
                    // DIRECTORIES AFTER FILES - Subfolders - lazy loaded recursively
                    ForEach(folder.subfolders, id: \.id) { subfolder in
                        FolderTreeView(
                            folder: subfolder,
                            level: level + 1,
                            currentFolderURL: currentFolderURL,
                            expandedFolders: expandedFolders,
                            showFavoritesOnly: showFavoritesOnly,
                            sortBy: sortBy,
                            sortOrder: sortOrder,
                            selectedColorLabel: selectedColorLabel,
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
    let selectedColorLabel: Int
    let onSelect: (MediaFile) -> Void
    
    // Helper function to check if file is liked (has green Finder tag)
    private func isFileLiked() -> Bool {
        do {
            let resourceValues = try mediaFile.url.resourceValues(forKeys: [.labelNumberKey])
            return resourceValues.labelNumber == selectedColorLabel
        } catch {
            return false
        }
    }
    
    var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width
            let isNarrow = availableWidth < 300
            let indentWidth = isNarrow ? max(0, CGFloat(level * 8 + 8)) : CGFloat(level * 16 + 16)
            
            Button(action: { onSelect(mediaFile) }) {
                HStack(spacing: isNarrow ? 3 : 6) {
                    // Indentation
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: indentWidth)
                    
                    // File icon (hide when very narrow)
                    if !isNarrow || availableWidth > 250 {
                        Image(systemName: mediaFile.type.systemImage)
                            .font(.caption2)
                            .foregroundColor(isSelected ? .accentColor : .white.opacity(0.6))
                            .frame(width: isNarrow ? 10 : 14)
                    }
                    
                    // File name
                    Text(mediaFile.name)
                        .font(.caption2)
                        .foregroundColor(isSelected ? .white : .white.opacity(0.8))
                        .fontWeight(isSelected ? .medium : .regular)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    
                    // Heart symbol for liked files
                    if isFileLiked() {
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundColor(.red)
                            .frame(width: isNarrow ? 8 : 12)
                    }
                    
                    Spacer(minLength: 0)
                    
                    // File size (hide when narrow)
                    if !isNarrow {
                        Text(mediaFile.formattedSize)
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .padding(.horizontal, isNarrow ? 4 : 8)
                .padding(.vertical, isNarrow ? 2 : 3)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(isSelected ? .white.opacity(0.1) : .clear)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(height: 20)
    }
}


// MARK: - Settings View
struct SettingsView: View {
    @Binding var selectedColorLabel: Int
    @Environment(\.dismiss) private var dismiss
    
    private let colorLabels: [(number: Int, name: String, color: Color, systemImage: String)] = [
        (0, "None", .gray, "circle"),
        (1, "Gray", .gray, "circle.fill"),
        (2, "Green", .green, "circle.fill"),
        (3, "Purple", .purple, "circle.fill"),
        (4, "Blue", .blue, "circle.fill"),
        (5, "Yellow", .yellow, "circle.fill"),
        (6, "Red", .red, "circle.fill"),
        (7, "Orange", .orange, "circle.fill")
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Custom header for macOS
            HStack {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(20)
            .background(.ultraThinMaterial)
            
            // Main content
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Like Color Label")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Choose which Finder color label to apply when you like a media file.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                        ForEach(colorLabels, id: \.number) { label in
                            Button(action: {
                                selectedColorLabel = label.number
                            }) {
                                VStack(spacing: 8) {
                                    ZStack {
                                        Circle()
                                            .fill(label.color)
                                            .frame(width: 32, height: 32)
                                        
                                        if selectedColorLabel == label.number {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 16, weight: .bold))
                                                .foregroundColor(.white)
                                        }
                                    }
                                    
                                    Text(label.name)
                                        .font(.caption)
                                        .foregroundColor(.primary)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(selectedColorLabel == label.number ? Color.accentColor.opacity(0.1) : Color.clear)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(selectedColorLabel == label.number ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: selectedColorLabel == label.number ? 2 : 1)
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("How it works")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            Image(systemName: "heart")
                                .foregroundColor(.red)
                                .font(.caption)
                                .frame(width: 16)
                            Text("Press 'L' or click Like to apply the selected color label")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        HStack(spacing: 12) {
                            Image(systemName: "heart.slash")
                                .foregroundColor(.secondary)
                                .font(.caption)
                                .frame(width: 16)
                            Text("Press 'L' again or click Unlike to remove the color label")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        HStack(spacing: 12) {
                            Image(systemName: "sidebar.left")
                                .foregroundColor(.accentColor)
                                .font(.caption)
                                .frame(width: 16)
                            Text("Liked files show a heart icon in the sidebar and can be filtered")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.leading, 8)
                }
                
                Spacer()
            }
            .padding(24)
        }
        .frame(minWidth: 400, minHeight: 500)
    }
}

#Preview {
    ContentView()
}
