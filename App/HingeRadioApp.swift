import RadioCore
import SwiftUI

@main
struct HingeRadioApp: App {
    @State private var model = RadioModel()
    /// The app's phase across all its scenes.
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                // The window's size is the pose's input. The keyboard shrinks the window's safe
                // area, not the window, so it must not read as a different window: a shorter
                // measure would flip the pose and close the Add sheet while the person types.
                .ignoresSafeArea(.keyboard)
                .onChange(of: scenePhase, initial: true) { _, phase in
                    model.phaseChanged(AppPhase(phase))
                }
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
