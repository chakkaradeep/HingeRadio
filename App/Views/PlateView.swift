import SwiftUI

/// The lower half, a pocket radio's front: the speaker grille with the preset row under it on
/// the left, and on the right the side wheels (`SideWheels`): volume above tuning.
struct PlateView: View {
    let model: RadioModel
    let em: CGFloat

    /// The Add sheet, opened from the preset row's "＋".
    @State private var adding = false

    var body: some View {
        HStack(alignment: .top, spacing: 1.1 * em) {
            VStack(alignment: .leading, spacing: 0.9 * em) {
                GrilleView(em: em)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                PresetRow(model: model, em: em) { adding = true }
            }
            SideWheels(model: model, em: em)
        }
        .padding(EdgeInsets(top: 0.4 * em, leading: 1.1 * em, bottom: 1 * em, trailing: 1.1 * em))
        .foregroundStyle(Face.ink)
        .sheet(isPresented: $adding) { AddStationPlaceholder() }
    }
}
