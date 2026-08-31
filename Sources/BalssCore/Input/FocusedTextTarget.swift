import AppKit
import ApplicationServices
import Foundation

/// The application and editable accessibility element that owned focus when
/// recording began. Keeping the element lets Balss notice a field or tab
/// change inside the same application, not only an application switch.
@MainActor
public struct FocusedTextTarget: @unchecked Sendable {
    private let processIdentifier: pid_t
    private let element: AXUIElement?

    public static func capture() -> FocusedTextTarget? {
        guard let application = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        return FocusedTextTarget(
            processIdentifier: application.processIdentifier,
            element: focusedElement(for: application.processIdentifier)
        )
    }

    public func isStillFocused() -> Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier
            == processIdentifier
        else {
            return false
        }

        // Fall back to application-level matching when a host does not expose
        // its focused element through Accessibility.
        guard let element else { return true }
        guard let current = Self.focusedElement(for: processIdentifier) else {
            return false
        }
        return CFEqual(element, current)
    }

    private static func focusedElement(for processIdentifier: pid_t) -> AXUIElement? {
        let application = AXUIElementCreateApplication(processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            application,
            kAXFocusedUIElementAttribute as CFString,
            &value
        ) == .success,
        let value,
        CFGetTypeID(value) == AXUIElementGetTypeID()
        else {
            return nil
        }
        return unsafeBitCast(value, to: AXUIElement.self)
    }
}
