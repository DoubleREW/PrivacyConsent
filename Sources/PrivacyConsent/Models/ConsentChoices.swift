//
//  ConsentChoices.swift
//
//
//  Created by Fausto Ristagno on 02/01/27.
//

import Foundation

/// Le scelte mostrate nella schermata "Personalizza", tenute da parte finché l'utente non esce.
struct ConsentChoices {
    var consents: [Consent] = []

    init() { }

    init(from consentManager: PrivacyConsentManager) {
        self.consents = consentManager.supportedConsentTypes.map {
            Consent(type: $0, status: consentManager.consentStatus(for: $0))
        }
    }

    mutating func grantAll() {
        for index in consents.indices {
            consents[index].granted = true
        }
    }

    /// Riporta nelle scelte mostrate un consenso cambiato altrove, per esempio da un'altra finestra.
    mutating func refresh(_ type: ConsentType, from consentManager: PrivacyConsentManager) {
        guard let index = consents.firstIndex(where: { $0.type == type }) else {
            return
        }

        consents[index].granted = consentManager.consentStatus(for: type).isGranted
    }

    /// Salva ciò che è mostrato: un interruttore spento vale come consenso negato.
    func apply(to consentManager: PrivacyConsentManager) {
        consentManager.setConsents(consents.map { ($0.type, $0.status) })
    }
}
