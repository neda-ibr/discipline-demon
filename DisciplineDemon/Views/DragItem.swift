import CoreTransferable
import Foundation
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Info.plist. A private type, so text fields won't accept dropped items as text.
    static let disciplineItem = UTType(exportedAs: "io.github.disciplinedemon.item")
}

/// What is being dragged: a task or a routine occurrence.
enum DragItem: Codable, Equatable, Transferable {
    case task(UUID)
    case occurrence(UUID)

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .disciplineItem)
    }
}
