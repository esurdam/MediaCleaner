# Media Cleaner - Claude Context File

## Project Overview
Media Cleaner is a macOS SwiftUI application for efficiently browsing, organizing, and managing large collections of media files (videos and images). The app provides a sidebar navigator with file/folder browsing and a main viewer with video playback controls.

## Key Features Implemented

### Core Functionality
- **Media File Support**: Videos (mp4, mov, avi, mkv, etc.) and Images (jpg, png, gif, heic, etc.)
- **Folder Navigation**: Hierarchical folder structure with expandable tree view
- **File Management**: Delete files (move to trash), like/unlike with Finder color labels
- **Video Playback**: Custom AVPlayer wrapper with seeking, play/pause, size controls
- **Performance**: Optimized loading with pagination (1000 files initial, load more on demand)

### Sidebar Navigator
- **File Prioritization**: Files displayed before directories for better UX
- **Sort Controls**: Sort by Name/Size/Created with Asc/Desc options (text labels, not icons)
- **Favorites Filter**: Toggle between all files and liked files only
- **Infinite Scroll**: Auto-load more files when scrolling to bottom
- **Manual Load More**: Button for explicit file loading
- **Search/Filter Integration**: Real-time filtering based on user preferences

### Video Controls
- **Keyboard Shortcuts**:
  - `←/→`: Seek backward/forward 10 seconds (videos) or navigate (images)
  - `↑/↓`: Navigate between media files
  - `Space`: Play/pause video
  - `L`: Like/unlike (applies selected color label)
  - `D`: Delete file
  - `T`: Toggle video size (Small/Medium/Large/Fullscreen)
- **Video Sizes**: Responsive sizing with aspect ratio preservation
- **Player Management**: Proper cleanup, debounced updates, cancellation support

### Settings System
- **Color Label Selection**: Choose from 8 Finder color labels (None, Gray, Green, Purple, Blue, Yellow, Red, Orange)
- **Settings Modal**: macOS-compatible sheet with visual color picker
- **Persistent State**: Settings maintained across sessions
- **Real-time Updates**: Changes immediately affect like/unlike functionality

## Architecture

### Main Components
- **ContentView**: Primary app container with state management
- **MediaFile**: Data model for media files with type detection and metadata
- **FolderItem**: Tree structure for folder hierarchy
- **SettingsView**: Color label configuration modal
- **Custom Views**:
  - `CustomVideoPlayer`: AVPlayerView wrapper for macOS
  - `FolderRowView`: Sidebar folder display
  - `MediaFileRowView`: Sidebar file display with like indicators
  - `FolderTreeView`: Recursive folder tree rendering

### State Management
```swift
// Core media state
@State private var mediaFiles: [MediaFile] = []
@State private var currentIndex: Int = 0
@State private var filteredMediaFiles: [MediaFile] { /* computed */ }

// Navigation state
@State private var showSidebar = true
@State private var selectedFolderURL: URL?
@State private var currentFolderURL: URL?
@State private var expandedFolders: Set<URL> = []

// Loading state
@State private var isLoading = false
@State private var loadingProgress: Double = 0.0
@State private var hasMoreFiles = false
@State private var isAutoLoading = false

// User preferences
@State private var showFavoritesOnly = false
@State private var sortBy: SortOption = .name
@State private var sortOrder: SortOrder = .ascending
@State private var selectedColorLabel: Int = 2 // Default green
```

### Performance Optimizations
- **Lazy Loading**: Uses `LazyVStack` for large file lists
- **Batch Processing**: 100-file batches with 1000-file initial load
- **Player Management**: Debounced updates, proper cleanup
- **Memory Efficiency**: Limited files per folder, cancellable tasks
- **Virtualization**: Only renders visible UI elements

## File Structure
```
MediaCleaner/
├── MediaCleanerApp.swift      # App entry point
├── ContentView.swift          # Main UI (2000+ lines)
├── MediaFile.swift           # Data model
└── Assets/                   # App icons, etc.
```

## Development Guidelines

### Code Conventions
- SwiftUI declarative UI patterns
- Async/await for file operations
- Proper error handling with user-friendly alerts
- State management with @State and @Binding
- Modular view decomposition for complex UI

### Testing Approach
- Build testing: `xcodebuild -project MediaCleaner.xcodeproj -configuration Debug build`
- Manual testing with large media collections
- Performance testing with 10k+ files
- Cross-format compatibility (various video/image types)

### Common Tasks
1. **Adding new keyboard shortcuts**: Modify `handleKeyPress` function
2. **UI layout changes**: Components are well-separated in ContentView
3. **New media types**: Update MediaFile extension arrays
4. **Performance tuning**: Adjust batch sizes and loading limits
5. **Settings expansion**: Add new options to SettingsView

## Known Issues & Considerations
- **External Volumes**: Handle trash unavailability with permanent delete option
- **Large Collections**: Pagination prevents memory issues but may need tuning
- **Player Cleanup**: Ensure proper AVPlayer disposal to prevent crashes
- **macOS Compatibility**: Uses macOS-specific APIs (Finder tags, NSOpenPanel)

## Recent Major Features Added
1. **Sidebar Sort/Filter Controls** (moved from header for better UX)
2. **Infinite Scroll Loading** (auto-load when scrolling to bottom)
3. **Video Seeking** (10-second seek with left/right arrows)
4. **Settings System** (color label customization)
5. **File Prioritization** (files before directories in sidebar)

## Build & Run
```bash
# Build project
xcodebuild -project MediaCleaner.xcodeproj -configuration Debug build

# Common build issues
# - Fix any @State property wrapper issues
# - Ensure proper View return types (use Group if needed)
# - Check for complex expressions (break into smaller parts)
```

This app represents a complete media management solution with professional-grade features optimized for macOS and large media collections.