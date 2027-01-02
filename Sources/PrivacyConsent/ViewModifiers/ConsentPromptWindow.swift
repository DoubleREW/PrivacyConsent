//
//  ConsentPromptWindow.swift
//
//
//  Created by Fausto Ristagno on 02/01/27.
//

import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Identifica la finestra di un `PrivacyConsentContext` e ne comunica lo stato al coordinatore.
final class ConsentPromptWindow {
    let id = ConsentPromptCoordinator.WindowID()

    private weak var coordinator: ConsentPromptCoordinator?

    func didBecomeVisible(in coordinator: ConsentPromptCoordinator) {
        self.coordinator = coordinator
        coordinator.windowDidBecomeVisible(id)
    }

    func didHide() {
        coordinator?.windowDidHide(id)
    }

    func didClose() {
        coordinator?.windowDidClose(id)
    }

    deinit {
        guard let coordinator else {
            return
        }

        // La vista può essere rimossa anche senza che la finestra si chiuda.
        // Rimandato, perché può succedere durante un aggiornamento di SwiftUI.
        DispatchQueue.main.async { [id] in
            coordinator.windowDidClose(id)
        }
    }
}

// `onDisappear` e `scenePhase` non bastano: il primo non garantisce la chiusura di una finestra,
// il secondo non è disponibile quando SwiftUI è ospitato da UIKit o AppKit.
#if os(macOS)
struct ConsentPromptWindowObserver: NSViewRepresentable {
    let promptWindow: ConsentPromptWindow
    let coordinator: ConsentPromptCoordinator

    func makeNSView(context: Context) -> ObserverView {
        ObserverView(promptWindow: promptWindow, coordinator: coordinator)
    }

    func updateNSView(_ nsView: ObserverView, context: Context) { }

    final class ObserverView: NSView {
        private let promptWindow: ConsentPromptWindow
        private let coordinator: ConsentPromptCoordinator
        private weak var observedWindow: NSWindow?

        init(promptWindow: ConsentPromptWindow, coordinator: ConsentPromptCoordinator) {
            self.promptWindow = promptWindow
            self.coordinator = coordinator
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()

            guard let window, window !== observedWindow else {
                return
            }

            let center = NotificationCenter.default
            center.removeObserver(self)
            center.addObserver(self, selector: #selector(windowDidBecomeVisible), name: NSWindow.didBecomeKeyNotification, object: window)
            center.addObserver(self, selector: #selector(windowWillClose), name: NSWindow.willCloseNotification, object: window)
            observedWindow = window

            promptWindow.didBecomeVisible(in: coordinator)
        }

        @objc private func windowDidBecomeVisible() {
            promptWindow.didBecomeVisible(in: coordinator)
        }

        @objc private func windowWillClose() {
            promptWindow.didClose()
        }
    }
}
#else
struct ConsentPromptWindowObserver: UIViewRepresentable {
    let promptWindow: ConsentPromptWindow
    let coordinator: ConsentPromptCoordinator

    func makeUIView(context: Context) -> ObserverView {
        ObserverView(promptWindow: promptWindow, coordinator: coordinator)
    }

    func updateUIView(_ uiView: ObserverView, context: Context) { }

    final class ObserverView: UIView {
        private let promptWindow: ConsentPromptWindow
        private let coordinator: ConsentPromptCoordinator
        private weak var observedScene: UIScene?

        init(promptWindow: ConsentPromptWindow, coordinator: ConsentPromptCoordinator) {
            self.promptWindow = promptWindow
            self.coordinator = coordinator
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()

            // Senza finestra non è chiusa: succede anche quando una vista a schermo intero copre questa.
            guard let scene = window?.windowScene, scene !== observedScene else {
                return
            }

            let center = NotificationCenter.default
            center.removeObserver(self)
            center.addObserver(self, selector: #selector(sceneDidBecomeVisible), name: UIScene.willEnterForegroundNotification, object: scene)
            center.addObserver(self, selector: #selector(sceneDidBecomeVisible), name: UIScene.didActivateNotification, object: scene)
            center.addObserver(self, selector: #selector(sceneDidEnterBackground), name: UIScene.didEnterBackgroundNotification, object: scene)
            center.addObserver(self, selector: #selector(sceneDidDisconnect), name: UIScene.didDisconnectNotification, object: scene)
            observedScene = scene

            if scene.activationState == .foregroundActive || scene.activationState == .foregroundInactive {
                promptWindow.didBecomeVisible(in: coordinator)
            }
        }

        @objc private func sceneDidBecomeVisible() {
            promptWindow.didBecomeVisible(in: coordinator)
        }

        @objc private func sceneDidEnterBackground() {
            promptWindow.didHide()
        }

        @objc private func sceneDidDisconnect() {
            NotificationCenter.default.removeObserver(self)
            promptWindow.didClose()
        }
    }
}
#endif
