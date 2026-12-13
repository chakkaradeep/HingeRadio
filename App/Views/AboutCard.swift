import RadioCore
import SwiftUI

/// The About sheet: what KW-101 is, the full dial to buy or restore, who makes it, where the
/// stations and the streams come from, and whose the station names are. Set in the radio's own
/// colours, in text styles so it grows with the text-size setting.
struct AboutCard: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let fullDial: FullDial
    /// Whether the phone has a hinge: the Duo gets a description of its own.
    let hasHinge: Bool
    /// What the last restore found wrong, under the link: no purchase, or no answer from the App
    /// Store. One at a time. The card's own: a newly opened card starts without it.
    @State private var restoreNote: String?
    /// How the last purchase asked for here went, under the paid button. The card's own.
    @State private var buyNote: BuyNote?
    /// True while a purchase, a restore or Try again is in flight, so a second tap does nothing:
    /// one store call at a time.
    @State private var storeBusy = false
    /// The store call in flight; cancelled when the card goes, so it then does nothing more. The
    /// call itself runs on (see `untouched`).
    @State private var storeWork: Task<Void, Never>?

    private enum BuyNote { case waiting, failed }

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

    /// What the radio is: the Duo's description, or the general one for other phones.
    static func pitch(hasHinge: Bool) -> (headline: String, body: String) {
        let shared = "You add the stations from their own websites, and a licensed station lands on the dial at its real frequency."
        if hasHinge {
            return ("A pocket radio for a phone that folds.",
                    "Hold the phone half open and KW-101 is a pocket radio: the dial above the fold, the speaker and two thumbwheels below. \(shared) Your stations stay on your phone.")
        }
        return ("A pocket radio with a real dial.",
                "KW-101 is drawn like a 1960s pocket radio: the dial on top, the speaker and two thumbwheels below. \(shared) Your stations stay on your device.")
    }

    /// Who makes it.
    static let studio = [
        "KW-101 is created and maintained by Axaily, an independent software studio focused on building small, well-considered tools.",
        "Axaily believes good software should feel calm, predictable, and respectful of attention. Tools should stay out of the way, do one thing well, and earn their place in your daily workflow.",
        "KW-101 reflects that approach: one radio, the stations you choose, and nothing in the way.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("About")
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
                    masthead
                    let pitch = Self.pitch(hasHinge: hasHinge)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pitch.headline).font(.headline)
                        Text(pitch.body).foregroundStyle(Face.muted)
                    }
                    fullDialEntry
                    studioSection
                    ForEach(Self.credits) { credit in
                        VStack(alignment: .leading, spacing: 2) {
                            label(credit.id)
                            Text(credit.sentence)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Text("The station names belong to their broadcasters. KW-101 is not affiliated with them.")
                        .foregroundStyle(Face.muted)
                    linkRows
                }
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(Face.ink)
        .padding(EdgeInsets(top: 28, leading: 24, bottom: 8, trailing: 24))
        .presentationBackground(Face.face)
        .preferredColorScheme(.light)
        .onDisappear { storeWork?.cancel() }
    }

    // MARK: - Parts

    /// The app's icon, its name and its version.
    private var masthead: some View {
        HStack(spacing: 14) {
            Image("AppIconDisplay")
                .resizable()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12.5, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(AppInfo.name).font(.title2.weight(.bold))
                Text("Version \(AppInfo.versionLine)")
                    .font(.subheadline)
                    .foregroundStyle(Face.ink.opacity(0.75))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Face.shade, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(AppInfo.name), version \(AppInfo.version), build \(AppInfo.build)")
    }

    private var studioSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Built by \(AppInfo.developer)".uppercased())
                .font(.footnote.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(Face.needleInk)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Self.studio, id: \.self) { paragraph in
                    Text(paragraph).foregroundStyle(Face.muted)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// One row for each address the app has, drawn as the Add sheet's "Need help finding a
    /// station?" row. Nothing at all when there are none.
    @ViewBuilder private var linkRows: some View {
        ForEach(AppInfo.links) { link in
            Button { openURL(link.url) } label: {
                HStack(spacing: 12) {
                    Image(systemName: link.symbol)
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                    Text(link.title).font(.body.weight(.semibold))
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.up.right")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 12)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(link.hint)
        }
    }

    private func label(_ text: String, header: Bool = false) -> some View {
        Text(text.uppercased())
            .font(.footnote.weight(.bold))
            .tracking(1.4)
            .foregroundStyle(Face.muted)
            .accessibilityHidden(!header)
            .accessibilityAddTraits(header ? .isHeader : [])
    }

    private func note(_ text: String, in colour: Color = Face.lampRed) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func linkText(_ text: String) -> some View {
        Text(text)
            .font(.body.weight(.semibold))
            .underline()
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }

    /// What the full dial is, with the way to buy it and to restore it.
    private var fullDialEntry: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("The full dial", header: true)
            if fullDial.owned {
                Text("Yours. This radio holds \(StationList.limit) stations.")
                    .accessibilityLabel("The full dial. Yours. This radio holds \(StationList.limit) stations.")
            } else {
                Text("This radio holds \(StationList.freeLimit) stations. The full dial holds \(StationList.limit), for one payment.")
                FullDialBuyButton(fullDial: fullDial, waiting: buyNote == .waiting, action: buy)
                // Each message sits by the control it is about; under the paid button, one at a time.
                if fullDial.shop == .noAnswer {
                    note(FullDial.storeNoAnswer)
                    Button(action: askAgain) { linkText("Try again") }
                        .buttonStyle(.plain)
                } else if let buyNote {
                    switch buyNote {
                    case .waiting: note(FullDial.waitingForApproval, in: Face.ink)   // not a failure
                    case .failed: note(FullDial.notThrough)
                    }
                }
                if fullDial.familyShared {
                    Text(FullDial.familySharing.trimmingCharacters(in: .whitespaces))
                        .font(.subheadline)
                        .foregroundStyle(Face.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(action: restore) { linkText("Restore a purchase") }
                    .buttonStyle(.plain)
                if let restoreNote { note(restoreNote) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Actions

    /// "Get the full dial": bought, the entry turns into the owned one by itself, as it reads
    /// `fullDial.owned`, and the full dial is said to be yours. Waiting and failed say so;
    /// cancelled says nothing.
    private func buy() {
        guard !storeBusy, buyNote != .waiting else { return }
        storeBusy = true
        buyNote = nil
        storeWork = Task {
            let outcome = await Self.untouched { await fullDial.buy() }
            if Task.isCancelled { return }
            storeBusy = false
            switch outcome {
            case .bought: AccessibilityNotification.Announcement(FullDial.bought).post()
            case .waiting: say(.waiting, FullDial.waitingForApproval)
            case .failed: say(.failed, FullDial.notThrough)
            case .cancelled: break
            }
        }
    }

    /// Found, the entry turns into the owned one by itself and the full dial is said to be yours;
    /// not found, or no answer from the App Store, it says so under the link, and says it aloud;
    /// cancelled says nothing.
    private func restore() {
        guard !storeBusy else { return }
        storeBusy = true
        restoreNote = nil
        storeWork = Task {
            let outcome = await Self.untouched { await fullDial.restore() }
            if Task.isCancelled { return }
            storeBusy = false
            switch outcome {
            case .found: AccessibilityNotification.Announcement(FullDial.bought).post()
            case .notFound: sayRestore(FullDial.noPurchase)
            case .noAnswer: sayRestore(FullDial.storeNoAnswer)
            case .cancelled: break
            }
        }
    }

    /// "Try again" after the App Store did not answer. Still no answer: said aloud, as the
    /// message does not change. One store call at a time, as with buy and restore.
    private func askAgain() {
        guard !storeBusy else { return }
        storeBusy = true
        storeWork = Task {
            await Self.untouched { await fullDial.askShop() }
            if Task.isCancelled { return }
            storeBusy = false
            if fullDial.shop == .noAnswer {
                AccessibilityNotification.Announcement(FullDial.storeNoAnswer).post()
            }
        }
    }

    /// Runs a store call in a task of its own, so leaving the card never cancels the store call
    /// itself: a purchase goes on whether the card is open or shut.
    private static func untouched<T: Sendable>(
        _ call: @escaping @MainActor () async -> T
    ) async -> T {
        await Task { @MainActor in await call() }.value
    }

    private func say(_ note: BuyNote, _ text: String) {
        buyNote = note
        AccessibilityNotification.Announcement(text).post()
    }

    private func sayRestore(_ text: String) {
        restoreNote = text
        AccessibilityNotification.Announcement(text).post()
    }
}
