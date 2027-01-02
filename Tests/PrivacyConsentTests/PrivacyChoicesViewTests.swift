#if os(macOS)
import XCTest
import SwiftUI
@testable import PrivacyConsent

@Observable
private final class SheetState {
    var isPresented = true
}

private struct SheetHost: View {
    @Bindable var state: SheetState
    let manager: PrivacyConsentManager

    var body: some View {
        Color.clear
            .frame(width: 600, height: 600)
            .sheet(isPresented: $state.isPresented) {
                NavigationStack {
                    PrivacyChoicesView()
                }
                .frame(width: 480, height: 480)
                .environment(manager)
            }
    }
}

@MainActor
final class PrivacyChoicesViewTests: XCTestCase {
    private func makeManager() -> PrivacyConsentManager {
        let manager = PrivacyConsentManager()
        manager.configure(
            supportedConsentTypes: [.crashReports, .usageStats],
            storage: InMemoryPrivacyConsentStorage())
        return manager
    }

    private func open(_ view: some View) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
        return window
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<100 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    func testSheetSavesOnlyWhenItCloses() async throws {
        let manager = makeManager()
        let state = SheetState()
        let window = open(SheetHost(state: state, manager: manager))
        defer { window.close() }

        try await waitUntil { window.attachedSheet != nil }
        try await Task.sleep(for: .seconds(1))
        XCTAssertNotNil(window.attachedSheet)
        XCTAssertTrue(manager.hasMissingConsents)

        state.isPresented = false
        try await waitUntil { !manager.hasMissingConsents }
        XCTAssertEqual(manager.consentStatus(for: .crashReports), .denied)
        XCTAssertEqual(manager.consentStatus(for: .usageStats), .denied)
    }

    func testAppKitWindowSavesWhenItCloses() async throws {
        let manager = makeManager()
        let modalExit = ConsentModalExit()
        let window = open(
            PrivacyChoicesView(savesOnClose: true)
                .frame(width: 480, height: 480)
                .environment(manager)
                .environment(\.consentModalExit, modalExit))
        defer { window.close() }

        try await waitUntil { modalExit.saveChoices != nil }
        XCTAssertTrue(manager.hasMissingConsents)

        modalExit.windowDidClose()
        XCTAssertEqual(manager.consentStatus(for: .crashReports), .denied)
        XCTAssertEqual(manager.consentStatus(for: .usageStats), .denied)
    }
}
#endif
