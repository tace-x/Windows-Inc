import Foundation

@MainActor
public protocol TextAcquiring: AnyObject {
    func acquireSelection(copyFallbackEnabled: Bool) async throws(TextAcquisitionError) -> SelectedText
    func acquireRichSelection(copyFallbackEnabled: Bool) async throws(TextAcquisitionError) -> SelectedRichText
}

public extension TextAcquiring {
    func acquireRichSelection(copyFallbackEnabled: Bool) async throws(TextAcquisitionError) -> SelectedRichText {
        let selected = try await acquireSelection(copyFallbackEnabled: copyFallbackEnabled)
        return SelectedRichText(selectedText: selected, rtfData: nil)
    }
}
