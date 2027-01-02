//
//  ConsentModalExit.swift
//
//
//  Created by Fausto Ristagno on 02/01/27.
//

import SwiftUI

/// Fa salvare le scelte in sospeso quando si chiude una finestra di AppKit, dove `onDisappear` non viene chiamato.
final class ConsentModalExit {
    var saveChoices: (() -> Void)?

    func windowDidClose() {
        let saveChoices = self.saveChoices
        self.saveChoices = nil
        saveChoices?()
    }
}

private struct ConsentModalExitEnvironmentKey: EnvironmentKey {
    static let defaultValue: ConsentModalExit? = nil
}

extension EnvironmentValues {
    var consentModalExit: ConsentModalExit? {
        get { self[ConsentModalExitEnvironmentKey.self] }
        set { self[ConsentModalExitEnvironmentKey.self] = newValue }
    }
}
