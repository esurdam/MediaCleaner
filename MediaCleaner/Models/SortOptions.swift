import SwiftUI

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