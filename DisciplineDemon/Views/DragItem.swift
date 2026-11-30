import Foundation

/// What is being dragged, carried as plain text ("dd-task:<uuid>" / "dd-occ:<uuid>").
enum DragItem: Equatable {
    case task(UUID)
    case occurrence(UUID)

    var string: String {
        switch self {
        case .task(let id): "dd-task:\(id.uuidString)"
        case .occurrence(let id): "dd-occ:\(id.uuidString)"
        }
    }

    init?(_ string: String) {
        let parts = string.split(separator: ":", maxSplits: 1)
        guard parts.count == 2, let id = UUID(uuidString: String(parts[1])) else { return nil }
        switch parts[0] {
        case "dd-task": self = .task(id)
        case "dd-occ": self = .occurrence(id)
        default: return nil
        }
    }
}
