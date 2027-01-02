import XCTest
@testable import PrivacyConsent

@MainActor
final class PrivacyConsentManagerTests: XCTestCase {
    private func makeManager() -> PrivacyConsentManager {
        let manager = PrivacyConsentManager()
        manager.configure(
            supportedConsentTypes: [.crashReports, .usageStats],
            storage: InMemoryPrivacyConsentStorage())
        return manager
    }

    func testMissingConsentsUntilAllAreSet() {
        let manager = makeManager()
        XCTAssertTrue(manager.hasMissingConsents)

        manager.setConsent(.crashReports, status: .denied)
        XCTAssertTrue(manager.hasMissingConsents)

        manager.setConsent(.usageStats, status: .grant)
        XCTAssertFalse(manager.hasMissingConsents)

        manager.resetConsents()
        XCTAssertTrue(manager.hasMissingConsents)
    }

    func testObserversFindAllTheConsentsUpdated() {
        let manager = makeManager()
        let recorder = ChangesRecorder()
        let observer = NotificationCenter.default.addObserver(forName: .privacyConsentDidChange, object: manager, queue: nil) { notification in
            let consent = notification.userInfo?["consent"] as! ConsentType
            MainActor.assumeIsolated {
                recorder.changed.append(consent)
                XCTAssertEqual(manager.consentStatus(for: .crashReports), .denied)
                XCTAssertEqual(manager.consentStatus(for: .usageStats), .grant)
                XCTAssertFalse(manager.hasMissingConsents)
            }
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        manager.setConsents([(.crashReports, .denied), (.usageStats, .grant)])
        XCTAssertEqual(recorder.changed, [.crashReports, .usageStats])

        manager.setConsents([(.crashReports, .denied), (.usageStats, .grant)])
        XCTAssertEqual(recorder.changed.count, 2, "I consensi invariati non vanno notificati")
    }

    // MARK: - Scelte della schermata "Personalizza"

    func testShowingAndEditingChoicesDoesNotSave() {
        let manager = makeManager()
        var choices = ConsentChoices(from: manager)
        XCTAssertEqual(choices.consents.map(\.granted), [false, false])

        choices.consents[0].granted = true
        choices.consents[1].granted = true
        choices.consents[1].granted = false

        XCTAssertTrue(manager.hasMissingConsents)
        XCTAssertEqual(manager.consentStatus(for: .crashReports), .unknown)
    }

    func testUntouchedChoicesAreDenied() {
        let manager = makeManager()
        ConsentChoices(from: manager).apply(to: manager)

        XCTAssertEqual(manager.consentStatus(for: .crashReports), .denied)
        XCTAssertEqual(manager.consentStatus(for: .usageStats), .denied)
        XCTAssertFalse(manager.hasMissingConsents)
    }

    func testAppliesWhatIsShown() {
        let manager = makeManager()
        var choices = ConsentChoices(from: manager)
        choices.consents[1].granted = true
        choices.apply(to: manager)

        XCTAssertEqual(manager.consentStatus(for: .crashReports), .denied)
        XCTAssertEqual(manager.consentStatus(for: .usageStats), .grant)
    }

    func testGrantAllIsSavedOnlyOnApply() {
        let manager = makeManager()
        var choices = ConsentChoices(from: manager)
        choices.grantAll()
        XCTAssertTrue(manager.hasMissingConsents)

        choices.apply(to: manager)
        XCTAssertTrue(manager.consentStatus(for: .crashReports).isGranted)
        XCTAssertTrue(manager.consentStatus(for: .usageStats).isGranted)
    }

    func testChoicesAlreadyExpressedAreKept() {
        let manager = makeManager()
        manager.setConsents([(.crashReports, .grant), (.usageStats, .denied)])

        let choices = ConsentChoices(from: manager)
        XCTAssertEqual(choices.consents.map(\.granted), [true, false])

        choices.apply(to: manager)
        XCTAssertEqual(manager.consentStatus(for: .crashReports), .grant)
        XCTAssertEqual(manager.consentStatus(for: .usageStats), .denied)
    }

    func testRefreshKeepsTheOtherEdits() {
        let manager = makeManager()
        var choices = ConsentChoices(from: manager)
        choices.consents[0].granted = true

        manager.setConsent(.usageStats, status: .grant)
        choices.refresh(.usageStats, from: manager)

        XCTAssertEqual(choices.consents.map(\.granted), [true, true])
    }
}

@MainActor
private final class ChangesRecorder {
    var changed: [ConsentType] = []
}
