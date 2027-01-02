import XCTest
import SwiftUI
@testable import PrivacyConsent

@MainActor
final class ConsentPromptCoordinatorTests: XCTestCase {
    private let first = UUID()
    private let second = UUID()

    func testOnlyOneWindowPrompts() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.setPromptNeeded(true)
        XCTAssertNil(coordinator.promptingWindow)

        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidBecomeVisible(second)
        XCTAssertEqual(coordinator.promptingWindow, first)
    }

    func testNoPromptWhenNotNeeded() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.windowDidBecomeVisible(first)
        XCTAssertNil(coordinator.promptingWindow)
    }

    func testLastUsedWindowPromptsAfterReset() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidBecomeVisible(second)
        coordinator.windowDidBecomeVisible(first)
        coordinator.setPromptNeeded(true)
        XCTAssertEqual(coordinator.promptingWindow, first)
    }

    func testClosingMovesThePromptToAnotherWindow() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.setPromptNeeded(true)
        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidBecomeVisible(second)

        coordinator.windowDidClose(first)
        XCTAssertEqual(coordinator.promptingWindow, second)
    }

    func testClosingTheOnlyWindowLeavesThePromptToTheNext() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.setPromptNeeded(true)
        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidClose(first)
        XCTAssertNil(coordinator.promptingWindow)

        coordinator.windowDidBecomeVisible(second)
        XCTAssertEqual(coordinator.promptingWindow, second)
    }

    func testClosingAnotherWindowKeepsThePrompt() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.setPromptNeeded(true)
        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidBecomeVisible(second)

        coordinator.windowDidClose(second)
        XCTAssertEqual(coordinator.promptingWindow, first)
    }

    func testHiddenWindowKeepsThePromptButDoesNotReceiveIt() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.setPromptNeeded(true)
        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidHide(first)
        coordinator.windowDidBecomeVisible(second)
        XCTAssertEqual(coordinator.promptingWindow, first)

        coordinator.windowDidHide(second)
        coordinator.windowDidClose(first)
        XCTAssertNil(coordinator.promptingWindow)

        coordinator.windowDidBecomeVisible(second)
        XCTAssertEqual(coordinator.promptingWindow, second)
    }

    func testWindowAlreadyPresentingTakesThePrompt() {
        let coordinator = ConsentPromptCoordinator()
        coordinator.windowDidBecomeVisible(first)
        coordinator.windowDidBecomeVisible(second)
        coordinator.window(first, isPresenting: true)

        coordinator.setPromptNeeded(true)
        XCTAssertEqual(coordinator.promptingWindow, first)
    }

    func testAnsweringEndsThePrompt() {
        let manager = PrivacyConsentManager()
        manager.configure(supportedConsentTypes: [.usageStats], storage: InMemoryPrivacyConsentStorage())
        manager.promptCoordinator.windowDidBecomeVisible(first)
        manager.promptCoordinator.windowDidBecomeVisible(second)
        XCTAssertEqual(manager.promptCoordinator.promptingWindow, first)

        manager.denyAll()
        XCTAssertNil(manager.promptCoordinator.promptingWindow)
    }

    #if os(macOS)
    func testRealWindowsPresentOneSheet() async throws {
        let manager = PrivacyConsentManager()
        manager.configure(supportedConsentTypes: [.usageStats], storage: InMemoryPrivacyConsentStorage())

        func openWindow() -> NSWindow {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 600), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: Color.clear.privacyConsentContext().environment(manager))
            window.orderFront(nil)
            return window
        }

        func waitUntil(_ condition: () -> Bool) async throws {
            for _ in 0..<100 where !condition() {
                try await Task.sleep(for: .milliseconds(50))
            }
        }

        let windows = [openWindow(), openWindow()]
        defer { windows.forEach { $0.close() } }
        try await waitUntil { windows.contains { $0.attachedSheet != nil } }
        try await Task.sleep(for: .seconds(1))

        // SwiftUI può mostrare per prima una finestra qualsiasi: conta che il foglio sia in una sola.
        XCTAssertEqual(windows.filter { $0.attachedSheet != nil }.count, 1)
        let prompting = try XCTUnwrap(windows.first { $0.attachedSheet != nil })
        let other = try XCTUnwrap(windows.first { $0 !== prompting })

        prompting.close()
        try await waitUntil { other.attachedSheet != nil }
        XCTAssertNotNil(other.attachedSheet)
        XCTAssertTrue(manager.hasMissingConsents)
    }
    #endif
}
