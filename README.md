# Media Cleaner - Native Mac App

A beautiful, modern native Mac application for quickly reviewing and organizing your media files (photos and videos) with an intuitive interface.

## ✨ Features

### 🎨 **Beautiful Native Design**
- **Glassmorphism UI** with blur effects and translucent materials
- **Dark theme** optimized for macOS
- **Smooth animations** and transitions
- **Responsive layout** that adapts to window size

### 🚀 **Powerful Functionality**
- **Drag & drop support** - Drop folders directly onto the app
- **Video & image support** - Handles all common formats
- **File statistics** - Shows file sizes and totals
- **Native video player** - Built-in AVKit integration
- **Trash integration** - Files are moved to Trash (recoverable)
- **Menu bar integration** - Quick access from menu bar

### ⌨️ **Keyboard Shortcuts**
- `←/→` Navigate between files
- `↑` Keep current file and move to next
- `↓` Delete current file
- `D` Delete current file (alternative)
- `Space` Play/pause videos

### 🔒 **Privacy & Security**
- **Sandboxed application** for security
- **User-selected file access** only
- **No network requests** - fully offline
- **No data collection**

## 🛠️ **Setup Instructions**

### **Prerequisites**
- macOS 14.0 or later
- Xcode 15.0 or later
- Swift 5.9 or later

### **Building the App**

1. **Open the project in Xcode:**
   ```bash
   open MediaCleaner.xcodeproj
   ```

2. **Select your development team:**
   - In Xcode, select the project in the navigator
   - Go to "Signing & Capabilities"
   - Select your Apple Developer account under "Team"

3. **Build and run:**
   - Press `Cmd+R` or click the play button
   - The app will build and launch

### **App Store Distribution**

To distribute via the Mac App Store:

1. **Update bundle identifier:**
   - Change `com.mediacleaner.app` to your unique identifier
   - Update in project settings

2. **Add app icons:**
   - Create app icons in various sizes (16x16 to 512x512)
   - Add them to `Assets.xcassets/AppIcon.appiconset/`

3. **Archive and upload:**
   - Product → Archive
   - Upload to App Store Connect

## 🎯 **Key Improvements Over Web Version**

### **Native Performance**
- **Faster file loading** with native FileManager
- **Smooth 60fps animations** with Core Animation
- **Efficient memory usage** with automatic resource management
- **Native video decoding** with AVFoundation

### **macOS Integration**
- **Finder integration** - Files moved to Trash
- **Drag & drop** from Finder
- **Native file dialogs** with proper permissions
- **Menu bar presence** for quick access
- **Window management** with proper sizing

### **Enhanced User Experience**
- **Glassmorphism design** with native materials
- **Adaptive layouts** for different window sizes
- **Proper keyboard navigation** with focus management
- **Native alerts** and confirmations
- **Accessibility support** built-in

## 📂 **Project Structure**

```
MediaCleaner/
├── MediaCleanerApp.swift      # Main app entry point
├── ContentView.swift          # Main UI view
├── MediaFile.swift           # Media file model
├── MediaCleaner.entitlements # App permissions
└── Assets.xcassets/          # App icons and assets
```

## 🎨 **Design System**

### **Colors**
- **Primary**: System accent color (blue)
- **Background**: Dark gradient with subtle color overlays
- **Glass**: Ultra-thin material with white borders
- **Text**: White with secondary gray variants

### **Typography**
- **Headlines**: System fonts with medium/bold weights
- **Body**: Regular system fonts
- **Captions**: Smaller system fonts for secondary info

### **Animations**
- **Spring animations** for button interactions
- **Smooth transitions** for navigation
- **Scale effects** for user feedback
- **Material blur** effects throughout

## 🔧 **Customization**

### **Adding New Media Types**
Edit `MediaFile.swift` to add support for additional formats:

```swift
private static let videoExtensions = [
    "mp4", "mov", "avi", "mkv", "wmv", "flv", "webm", "m4v", "3gp", "mpg", "mpeg"
    // Add your formats here
]
```

### **Changing Keyboard Shortcuts**
Modify the `handleKeyPress` function in `ContentView.swift`:

```swift
private func handleKeyPress(_ keyPress: KeyPress) -> KeyPress.Result {
    // Add your custom shortcuts here
}
```

### **Customizing UI Colors**
Update the gradient colors in `backgroundView`:

```swift
LinearGradient(
    colors: [
        Color.black,
        Color(red: 0.05, green: 0.05, blue: 0.1), // Customize this
        Color.black
    ],
    startPoint: .topLeading,
    endPoint: .bottomTrailing
)
```

## 🚀 **Future Enhancements**

- **Bulk operations** - Select multiple files
- **Undo functionality** - Restore deleted files
- **Sorting options** - By date, size, name
- **Filter capabilities** - Show only videos/images
- **Slideshow mode** - Auto-advance through media
- **Export options** - Copy selected files to new location
- **Statistics view** - Detailed analytics about your media

## 📝 **License**

This project is open source. Feel free to use, modify, and distribute as needed.

---

Enjoy your beautiful, native Mac media cleaning experience! 🎉