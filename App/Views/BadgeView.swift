import SwiftUI

/// The maker's badge: "KW-101" printed in plain strokes like a model plate, over a row of Morse
/// code that spells RADIO and ends in the orange needle. Artwork from `tools/build_badge.py`.
/// VoiceOver skips it unless a face gives it a label.
struct BadgeView: View {
    let height: CGFloat

    /// The letters' baseline, down from the artwork's top, over its height.
    private nonisolated static let baseline: CGFloat = 44.0 / 64

    var body: some View {
        Image("Badge")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .alignmentGuide(.firstTextBaseline) { $0.height * Self.baseline }
            .alignmentGuide(.lastTextBaseline) { $0.height * Self.baseline }
            .accessibilityHidden(true)
    }
}
