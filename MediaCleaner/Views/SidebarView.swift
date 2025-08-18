import SwiftUI

struct SidebarView: View {
    @Binding var sortBy: SortOption
    @Binding var sortOrder: SortOrder
    @Binding var showFavoritesOnly: Bool
    
    let currentFolderURL: URL?
    let selectedFolderURL: URL?
    let folderStructure: [FolderItem]
    let mediaFiles: [MediaFile]
    let expandedFolders: Set<URL>
    let selectedColorLabel: Int
    let loadedFileCount: Int
    let hasMoreFiles: Bool
    let isAutoLoading: Bool
    
    let getParentFolder: (URL) -> URL?
    let loadMediaFiles: (URL) -> Void
    let loadMoreFiles: () -> Void
    let autoLoadMoreFiles: () -> Void
    let selectMediaFile: (MediaFile) -> Void
    let toggleFolderExpansion: (FolderItem) -> Void
    let isFileLiked: (URL) -> Bool
    let sortMediaFiles: ([MediaFile]) -> [MediaFile]
    
    var body: some View {
        VStack(spacing: 0) {
            // Sidebar header with navigation
            SidebarHeaderView(
                currentFolderURL: currentFolderURL,
                sortBy: $sortBy,
                sortOrder: $sortOrder,
                showFavoritesOnly: $showFavoritesOnly,
                getParentFolder: getParentFolder,
                loadMediaFiles: loadMediaFiles
            )
            
            // Folder tree with virtualization and infinite scroll
            SidebarContentView(
                selectedFolderURL: selectedFolderURL,
                folderStructure: folderStructure,
                mediaFiles: mediaFiles,
                currentFolderURL: currentFolderURL,
                expandedFolders: expandedFolders,
                showFavoritesOnly: showFavoritesOnly,
                selectedColorLabel: selectedColorLabel,
                loadedFileCount: loadedFileCount,
                hasMoreFiles: hasMoreFiles,
                isAutoLoading: isAutoLoading,
                selectMediaFile: selectMediaFile,
                toggleFolderExpansion: toggleFolderExpansion,
                loadMoreFiles: loadMoreFiles,
                autoLoadMoreFiles: autoLoadMoreFiles,
                isFileLiked: isFileLiked,
                sortMediaFiles: sortMediaFiles
            )
        }
        .background(.clear)
        .overlay(
            Rectangle()
                .frame(width: 1)
                .foregroundColor(.white.opacity(0.15)),
            alignment: .trailing
        )
    }
}

struct SidebarHeaderView: View {
    let currentFolderURL: URL?
    @Binding var sortBy: SortOption
    @Binding var sortOrder: SortOrder
    @Binding var showFavoritesOnly: Bool
    
    let getParentFolder: (URL) -> URL?
    let loadMediaFiles: (URL) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Folders")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                
                Spacer()
                
                // Parent folder navigation
                if let currentFolder = currentFolderURL,
                   let parentFolder = getParentFolder(currentFolder) {
                    Button(action: { 
                        loadMediaFiles(parentFolder)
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
    }
}

struct SidebarContentView: View {
    let selectedFolderURL: URL?
    let folderStructure: [FolderItem]
    let mediaFiles: [MediaFile]
    let currentFolderURL: URL?
    let expandedFolders: Set<URL>
    let showFavoritesOnly: Bool
    let selectedColorLabel: Int
    let loadedFileCount: Int
    let hasMoreFiles: Bool
    let isAutoLoading: Bool
    
    let selectMediaFile: (MediaFile) -> Void
    let toggleFolderExpansion: (FolderItem) -> Void
    let loadMoreFiles: () -> Void
    let autoLoadMoreFiles: () -> Void
    let isFileLiked: (URL) -> Bool
    let sortMediaFiles: ([MediaFile]) -> [MediaFile]
    
    var body: some View {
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
                            onSelect: { folder in loadMediaFiles(folder.url) },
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
                                    isSelected: false, // TODO: Check if selected
                                    selectedColorLabel: selectedColorLabel,
                                    onSelect: selectMediaFile
                                )
                            }
                            
                            // Load more files section
                            if hasMoreFiles {
                                LoadMoreFilesView(
                                    loadedFileCount: loadedFileCount,
                                    hasMoreFiles: hasMoreFiles,
                                    isAutoLoading: isAutoLoading,
                                    loadMoreFiles: loadMoreFiles,
                                    autoLoadMoreFiles: autoLoadMoreFiles
                                )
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
                                sortBy: SortOption.name, // Default sort option
                                sortOrder: SortOrder.ascending,
                                selectedColorLabel: selectedColorLabel,
                                onFolderSelect: { folder in loadMediaFiles(folder.url) },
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
    
    private func calculateTotalMediaCount(_ folders: [FolderItem]) -> Int {
        return folders.reduce(0) { total, folder in
            total + folder.totalMediaCount
        }
    }
}

struct LoadMoreFilesView: View {
    let loadedFileCount: Int
    let hasMoreFiles: Bool
    let isAutoLoading: Bool
    let loadMoreFiles: () -> Void
    let autoLoadMoreFiles: () -> Void
    
    var body: some View {
        VStack(spacing: 8) {
            // Manual load more button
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
            
            // Auto-load trigger point
            HStack {
                if isAutoLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                        .tint(.accentColor)
                    Text("Loading more files...")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                } else {
                    Image(systemName: "arrow.down.circle")
                        .font(.caption2)
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("Scroll for more...")
                        .font(.caption2)
                        .foregroundColor(.secondary.opacity(0.7))
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial.opacity(0.3), in: RoundedRectangle(cornerRadius: 6))
            .id("loadMoreTrigger")
            .onAppear {
                if hasMoreFiles && !isAutoLoading {
                    autoLoadMoreFiles()
                }
            }
        }
    }
}