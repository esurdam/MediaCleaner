import SwiftUI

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