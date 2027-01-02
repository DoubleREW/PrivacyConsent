//
//  PrivacyChoicesView.swift
//
//
//  Created by Fausto Ristagno on 15/11/21.
//

import SwiftUI

struct PrivacyChoicesView: View {
    @Environment(PrivacyConsentManager.self)
    private var consentManager

    @Environment(\.consentModalExit)
    private var modalExit

    private let savesOnClose: Bool
    private let completionCallback: (() -> Void)?

    @State
    private var choices = ConsentChoices()

    /// - Parameter savesOnClose: `true` se la chiusura non fa sparire la vista, perché non è in un foglio di SwiftUI.
    init(savesOnClose: Bool = false, onCompletion completionCallback: (() -> Void)? = nil) {
        self.savesOnClose = savesOnClose
        self.completionCallback = completionCallback
    }

    var body: some View {
        VStack {
            #if os(macOS)
            Form {
                consentList
            }
            .formStyle(.grouped)
            #else
            List {
                consentList
            }
            #endif
            Spacer()
            VStack {
                Button(String(localized: "Accept all", bundle: .module)) {
                    acceptAll()
                }
                .buttonStyle(.primary)
                Button(String(localized: "Close", bundle: .module)) {
                    close()
                }
                .buttonStyle(.secondary)
            }
            .padding()
        }
        .onAppear(perform: {
            choices = ConsentChoices(from: consentManager)
            modalExit?.saveChoices = { choices.apply(to: consentManager) }
        })
        // Le scelte si salvano solo all'uscita, qualunque sia, e a foglio sparito: chi aspetta i consensi può così
        // presentare altro, come il modulo della pubblicità, che durante la chiusura andrebbe perso.
        .onDisappear(perform: {
            modalExit?.saveChoices = nil
            choices.apply(to: consentManager)
        })
        .onReceive(NotificationCenter.default.publisher(for: .privacyConsentDidChange, object: consentManager)) { notification in
            if let type = notification.userInfo?["consent"] as? ConsentType {
                choices.refresh(type, from: consentManager)
            } else {
                choices = ConsentChoices(from: consentManager)
            }
        }
    }

    private var consentList: some View {
        ForEach($choices.consents) { consent in
            ConsentView(consent: consent)
        }
    }

    private func close() {
        if savesOnClose {
            choices.apply(to: consentManager)
        }

        completionCallback?()
    }

    private func acceptAll() {
        choices.grantAll()

        // Lascia vedere gli interruttori accesi prima di uscire.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) {
            close()
        }
    }
}

struct PrivacyChoicesView_Previews: PreviewProvider {
    static var previews: some View {
        let consentManager = PrivacyConsentManager()

        NavigationStack {
            PrivacyChoicesView()
        }
        .onAppear(perform: {
            consentManager.configure(
                supportedConsentTypes: [.crashReports, .usageStats],
                storage: InMemoryPrivacyConsentStorage()
            )
        })
        .environment(consentManager)
    }
}
