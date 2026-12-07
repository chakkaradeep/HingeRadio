import RadioCore
import SwiftUI

@main
struct KW101App: App {
    @State private var model = RadioModel()
    /// The one purchase: whether the full dial is owned, and the store's offer of it.
    @State private var fullDial = FullDial()
    /// The app's phase across all its scenes.
    @Environment(\.scenePhase) private var scenePhase

    /// True when the app is only hosting the tests. Its own dial then stays off the store: the tests'
    /// purchases would reach it, it would finish their transactions, and save what they bought as
    /// the app's own answer.
    private static var hostingTests: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        #else
        false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model, fullDial: fullDial)
                // The window's size is the pose's input. The keyboard shrinks the window's safe
                // area, not the window, so it must not read as a different window: a shorter
                // measure would flip the pose and close the Add sheet while the person types.
                .ignoresSafeArea(.keyboard)
                .onChange(of: scenePhase, initial: true) { _, phase in
                    model.phaseChanged(AppPhase(phase))
                }
                .task { if !Self.hostingTests { fullDial.start() } }
        }
    }
}

private extension AppPhase {
    /// A phase the system adds later counts as inactive, which never stops the radio.
    init(_ phase: ScenePhase) {
        switch phase {
        case .active: self = .active
        case .background: self = .background
        case .inactive: self = .inactive
        @unknown default: self = .inactive
        }
    }
}
