import RadioCore
import SwiftUI

/// The "About the dial" sheet: where the stations and the streams come from, and whose the
/// station names are. Set in the radio's own colours, in text styles so it grows with the
/// text-size setting.
struct AboutCard: View {
    @Environment(\.dismiss) private var dismiss
    let fullDial: FullDial
    /// What the last restore found wrong, under the link: no purchase, or no answer from the App
    /// Store. One at a time. The card's own: a newly opened card starts without it.
    @State private var restoreNote: String?
    /// True while a restore is in flight, so a second tap does nothing.
    @State private var restoring = false
    /// The restore in flight; cancelled when the card goes, so it then does nothing more.
    @State private var restoreWork: Task<Void, Never>?

    /// One credit: what it is for, and who it is owed to.
    private struct Credit: Identifiable {
        let id: String
        let sentence: String
        init(_ id: String, _ sentence: String) { (self.id, self.sentence) = (id, sentence) }
    }

    private static let credits = [
        Credit("Stations", "Stations you add are looked up in the FCC's public list of licensed stations, which gives their frequency and town."),
        Credit("Streams", "You add the streams, from each station's own website. KW-101 plays them from the station and keeps no copy."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("About the dial")
                    .font(.title2.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                Button("Done") { dismiss() }
                    .font(.body.weight(.bold))
                    .foregroundStyle(Face.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Face.shade, in: Capsule())
            }
            .padding(.bottom, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Self.credits) { credit in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(credit.id.uppercased())
                                .font(.footnote.weight(.bold))
                                .tracking(1.4)
                                .foregroundStyle(Face.muted)
                                .accessibilityHidden(true)
                            Text(credit.sentence)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    fullDialEntry
                    Text("The station names belong to their broadcasters. KW-101 is not affiliated with them.")
                        .foregroundStyle(Face.muted)
                }
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(Face.ink)
        .padding(EdgeInsets(top: 28, leading: 24, bottom: 8, trailing: 24))
        .presentationBackground(Face.face)
        .preferredColorScheme(.light)
        .onDisappear { restoreWork?.cancel() }
    }

    /// What the full dial is, and a way to restore it. Information, not a second place to sell.
    private var fullDialEntry: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("The full dial".uppercased())
                .font(.footnote.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(Face.muted)
                .accessibilityHidden(true)
            if fullDial.owned {
                Text("Yours. This radio holds \(StationList.limit) stations.")
                    .accessibilityLabel("The full dial. Yours. This radio holds \(StationList.limit) stations.")
            } else {
                Text("This radio holds \(StationList.freeLimit) stations. The full dial holds \(StationList.limit), for one payment.")
                Button(action: restore) {
                    Text("Restore a purchase")
                        .font(.body.weight(.semibold))
                        .underline()
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if let restoreNote {
                    Text(restoreNote)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Face.lampRed)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Found, the entry turns into the owned one by itself, as it reads `fullDial.owned`, and the
    /// full dial is said to be yours; not found, or no answer from the App Store, it says so under
    /// the link, and says it aloud; cancelled says nothing.
    private func restore() {
        guard !restoring else { return }
        restoring = true
        restoreNote = nil
        restoreWork = Task {
            // A task of its own, so leaving the card never cancels the store call itself.
            let outcome = await Task { @MainActor in await fullDial.restore() }.value
            if Task.isCancelled { return }
            restoring = false
            switch outcome {
            case .found: AccessibilityNotification.Announcement(FullDial.bought).post()
            case .notFound: say(FullDial.noPurchase)
            case .noAnswer: say(FullDial.storeNoAnswer)
            case .cancelled: break
            }
        }
    }

    private func say(_ text: String) {
        restoreNote = text
        AccessibilityNotification.Announcement(text).post()
    }
}
