import Foundation

struct MediaFileSorter {
    static func sort(_ files: [MediaFile], by sortBy: SortOption, order sortOrder: SortOrder) -> [MediaFile] {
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
}