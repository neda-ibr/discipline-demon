import AppKit
import Foundation

/// Links to the project's GitHub page.
enum FeedbackLinks {
    static let repo = URL(string: "https://github.com/neda-ibr/discipline-demon")!
    /// Opens GitHub's "new issue" form, pre-filled with the feature request template.
    static let featureRequest = URL(string: "https://github.com/neda-ibr/discipline-demon/issues/new?template=feature_request.md")!

    @MainActor
    static func requestFeature() {
        NSWorkspace.shared.open(featureRequest)
    }
}
