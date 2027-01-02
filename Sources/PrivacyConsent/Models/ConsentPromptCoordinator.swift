//
//  ConsentPromptCoordinator.swift
//
//
//  Created by Fausto Ristagno on 02/01/27.
//

import Foundation

/// Sceglie l'unica finestra dell'app che chiede automaticamente i consensi mancanti.
@Observable
final class ConsentPromptCoordinator {
    typealias WindowID = UUID

    /// La finestra incaricata della richiesta, `nil` se non serve o se nessuna finestra è visibile.
    private(set) var promptingWindow: WindowID?

    /// Finestre visibili, l'ultima usata è in fondo.
    @ObservationIgnored
    private var visibleWindows: [WindowID] = []

    /// Finestre che mostrano il foglio dei consensi, anche se aperto volontariamente.
    @ObservationIgnored
    private var presentingWindows: Set<WindowID> = []

    @ObservationIgnored
    private var isPromptNeeded = false

    func setPromptNeeded(_ isNeeded: Bool) {
        guard isNeeded != isPromptNeeded else {
            return
        }

        isPromptNeeded = isNeeded

        if isNeeded {
            assignPromptIfNeeded()
        } else {
            promptingWindow = nil
        }
    }

    func windowDidBecomeVisible(_ id: WindowID) {
        visibleWindows.removeAll { $0 == id }
        visibleWindows.append(id)
        assignPromptIfNeeded()
    }

    /// Una finestra in secondo piano mantiene la richiesta che sta mostrando, ma non ne riceve di nuove.
    func windowDidHide(_ id: WindowID) {
        visibleWindows.removeAll { $0 == id }
    }

    func windowDidClose(_ id: WindowID) {
        visibleWindows.removeAll { $0 == id }
        presentingWindows.remove(id)

        if promptingWindow == id {
            promptingWindow = nil
            assignPromptIfNeeded()
        }
    }

    func window(_ id: WindowID, isPresenting: Bool) {
        if isPresenting {
            presentingWindows.insert(id)
        } else {
            presentingWindows.remove(id)
        }
    }

    private func assignPromptIfNeeded() {
        guard isPromptNeeded, promptingWindow == nil else {
            return
        }

        // Se un foglio è già aperto la richiesta è quella, non ne serve un altro.
        promptingWindow = visibleWindows.last { presentingWindows.contains($0) }
            ?? presentingWindows.first
            ?? visibleWindows.last
    }
}
