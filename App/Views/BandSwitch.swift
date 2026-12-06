import SwiftUI

/// Holds the band switch's place on the plates, the same height, and draws nothing: the bands are
/// gone, and the preset row takes this place.
struct BandSwitch: View {
    let model: RadioModel
    let em: CGFloat

    /// The height of the slot the knob ran in.
    static func track(em: CGFloat) -> CGFloat { max(26, 0.7 * em) }

    var body: some View {
        let size = Face.printed(em: em)
        Color.clear
            .frame(height: max(44, 1.45 * Self.track(em: em) + size * 1.2))
            .accessibilityHidden(true)
    }
}

/// Only so `BandKey` (Face.swift) still compiles until it goes with this file; nothing makes one.
struct City {
    let key: String
    var isHere: Bool { false }
}
