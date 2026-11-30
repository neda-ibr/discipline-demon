import AppKit
import DisciplineCore

/// Opens a new email with the schedule filled in. The user picks the recipient and sends it.
enum EmailComposer {
    @MainActor
    static func compose(subject: String, body: String) {
        if let service = NSSharingService(named: .composeEmail), service.canPerform(withItems: [body]) {
            service.subject = subject
            service.perform(withItems: [body])
        } else {
            NSWorkspace.shared.open(DaySummary.mailtoURL(subject: subject, body: body))
        }
    }
}
