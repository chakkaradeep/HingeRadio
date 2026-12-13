import SwiftUI

/// The ink capsule that buys the full dial, with the store's own price; off, with no price, until
/// the store has answered; off, with its price, while a purchase waits for approval; spinning
/// while a purchase is under way.
struct FullDialBuyButton: View {
    let fullDial: FullDial
    /// A purchase is waiting for approval.
    let waiting: Bool
    let action: () -> Void

    var body: some View {
        let ready = fullDial.shop == .ready && !waiting
        let price = fullDial.price.map { " · \($0)" } ?? ""
        return Button(action: action) {
            ZStack {
                Text("Get the full dial" + price).opacity(fullDial.buying ? 0 : 1)
                if fullDial.buying { ProgressView().tint(Face.face) }
            }
            .font(.body.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Face.face)
            .background(ready ? Face.ink : Face.muted, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!ready || fullDial.buying)
        .accessibilityLabel("Get the full dial" + price)
    }
}
