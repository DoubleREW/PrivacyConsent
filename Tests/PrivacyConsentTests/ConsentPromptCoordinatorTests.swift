import XCTest
import SwiftUI
@testable import PrivacyConsent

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
    @MainActor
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

        let windowA = openWindow()
        let windowB = openWindow()
        try await waitUntil { windowA.attachedSheet != nil }
        try await Task.sleep(for: .seconds(1))
        XCTAssertNotNil(windowA.attachedSheet)
        XCTAssertNil(windowB.attachedSheet)

        windowA.close()
        try await waitUntil { windowB.attachedSheet != nil }
        XCTAssertNotNil(windowB.attachedSheet)
        XCTAssertTrue(manager.hasMissingConsents)

        windowB.close()
    }
    #endif
}
