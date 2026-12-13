import RadioCore
import SafariServices
import SwiftUI

/// The Add sheet: paste a station's own stream link, see that it plays, find the station in the
/// FCC's list (or, for a station the FCC does not list, give it a name: an internet station, at a
/// free spot on the dial), and add it to the dial. Set in the radio's colours, in text styles, as the About
/// card is.
struct AddStationSheet: View {
    let model: RadioModel
    /// Whether the full dial is owned, and the store's offer of it. Offered here where Add would
    /// be, and on the About card (opened from the bottom of this sheet); never brought up by the
    /// sheet itself.
    let fullDial: FullDial

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What the link field holds, as typed or pasted.
    @State private var link = ""
    /// The link last checked, so editing it starts over and the same link is not checked twice.
    @State private var checkedLink: String?
    @State private var check = Check.idle
    @State private var finding = Finding.idle
    /// The call sign or name field, for "Which station is this?".
    @State private var callSign = ""
    /// Why the last call sign found nothing, under its field.
    @State private var callSignNote: String?
    /// Why Add did not add, under the button; with the offer, why Replace did not, under it.
    @State private var addNote: String?
    /// The station Add or "Replace last station" would put in another's place, while the person
    /// decides.
    @State private var replacing: Replacement?
    /// True while a purchase or a restore asked for here is in flight, so a second tap does
    /// nothing: a pinned dial's `buy()` answers without ever setting `buying`.
    @State private var storeBusy = false
    /// How the last purchase asked for here went, under the paid button. The sheet's own: a newly
    /// opened sheet starts without it.
    @State private var buyNote: BuyNote?
    /// What the last restore asked for here found wrong, under the link: no purchase, or no answer
    /// from the App Store. One at a time; a new restore clears it.
    @State private var restoreNote: String?
    @State private var directoryShown = false
    @State private var aboutShown = false
    /// True once a station has gone on the dial: the sheet is closing, and Add does nothing more.
    @State private var added = false
    /// The check or lookup in flight; a new one cancels it.
    @State private var work: Task<Void, Never>?
    /// A buy, restore or Try again in flight. Cancelled when the sheet goes, so the sheet then
    /// does nothing more; the store call itself runs on untouched (see `untouched`).
    @State private var storeWork: Task<Void, Never>?
    @FocusState private var focus: Field?

    private enum Field { case link, callSign }

    private enum Check: Equatable {
        case idle, checking
        case failed(String)
        case plays(stream: URL, format: String, kbps: Int?)
    }

    private enum Finding: Equatable {
        case idle
        /// The FCC is being asked about the call sign the stream named, or (`typed`) the one the
        /// person typed.
        case lookingUp(typed: Bool)
        /// "Which station is this?"
        case asking
        case found(Station)
    }

    private enum BuyNote { case waiting, failed }

    /// One alert for both ways a station takes another's place: Add at a taken frequency, and
    /// "Replace last station".
    private enum Replacement {
        case atFrequency(old: Station, new: Station)
        case last(old: Station, new: Station)

        var old: Station { switch self { case let .atFrequency(old, _), let .last(old, _): old } }
        var new: Station { switch self { case let .atFrequency(_, new), let .last(_, new): new } }
    }

    /// One checker for the app's life: one ephemeral session, not one per sheet.
    private static let checker = LinkChecker()

    // MARK: - Copy

    private static let note = "Most stations list a link for other players on their website, often on a Listen or Streaming page."
    private static let webPage = "That's a web page, not a stream. Look for a Listen or Streaming page on the station's website."
    private static let insecure = "This stream isn't secure (http), and iOS won't play it."
    private static let noAnswer = "That link didn't answer. Check it and try again."
    private static let unplayable = "KW-101 can't play that link. Check it and try again."
    private static let typeACallSign = "Type a call sign such as KEXP, or the station's name."
    private static let internetNote = "Not in the FCC's list, so it goes on the dial as an internet station, at a free spot."
    private static let fccNoAnswer = "The FCC's list didn't answer. Try again."
    private static let aboutDirectory = "You can always paste a link yourself. If you would rather browse, Radio Browser is a community-run directory of stations. It is separate from KW-101, which does not run it or choose what it lists. If you let it use your location, that goes to Radio Browser, not to KW-101."
    private static let fullDialNote = "Your radio holds \(StationList.freeLimit) stations. Get the full dial and add more."
    private static let full = "Your radio is full. Remove a station first."
    private static let responsibility = "KW-101 does not own, host or license any stream. You are solely responsible for the links you add and for your right to play them."

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    linkSection
                    if case .plays = check {
                        stationSection
                    }
                    if case .found = finding {
                        addSection
                    }
                    Spacer(minLength: 12)
                    directoryNote
                    directoryButton
                    aboutButton
                    responsibilityNote
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .font(.body)
        .foregroundStyle(Face.ink)
        .tint(Face.ink)
        .padding(EdgeInsets(top: 28, leading: 24, bottom: 8, trailing: 24))
        .presentationBackground(Face.face)
        .preferredColorScheme(.light)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: check)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: finding)
        .onChange(of: link) { old, text in
            // Editing the link starts over.
            if text.trimmingCharacters(in: .whitespacesAndNewlines) != checkedLink { reset() }
            // A whole link pasted into the empty field is checked at once, as if Go were pressed.
            if old.isEmpty, text.count > 8, text.lowercased().hasPrefix("http") {
                focus = nil
                checkLink()
            }
        }
        .onChange(of: focus) { old, new in
            // Leaving the field with a typed link checks it, as Go does.
            if old == .link, new == nil { checkLink() }
        }
        .alert(replacing.map(Self.question) ?? "",
               isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }),
               presenting: replacing) { replacement in
            Button("Replace", role: .destructive) { replace(replacement) }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $directoryShown) {
            SafariView(url: DirectoryLink.url)
                .ignoresSafeArea()
        }
        .sheet(isPresented: $aboutShown) {
            AboutCard(fullDial: fullDial, hasHinge: model.hasHinge)
                .presentationDetents([.large])
        }
        .onDisappear {
            work?.cancel()
            storeWork?.cancel()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Add a station")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            Button { dismiss() } label: {
                Text("Cancel")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Face.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Face.shade, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 16)
    }

    // MARK: - The link

    private var linkSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            label("Stream link")
            TextField("https://", text: $link)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .focused($focus, equals: .link)
                .onSubmit(checkLink)
                .padding(.horizontal, 14)
                .padding(.trailing, check == .checking ? 30 : 0)
                .frame(minHeight: 48)
                .background(Face.shade, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Face.ink.opacity(0.25), lineWidth: 1))
                .overlay(alignment: .trailing) {
                    if check == .checking {
                        ProgressView()
                            .padding(.trailing, 14)
                            .accessibilityLabel("Checking the link")
                    }
                }
                .accessibilityLabel("Stream link")
            linkStatus
        }
    }

    @ViewBuilder private var linkStatus: some View {
        switch check {
        case .idle:
            // At the free limit the note says so, in the same paragraph: plain text, no price.
            aside(model.stations.saysFullDial(fullDial: fullDial.owned)
                  ? Self.note + " " + Self.fullDialNote : Self.note)
        case .checking:
            EmptyView()
        case let .failed(text):
            message(text)
        case let .plays(_, format, kbps):
            HStack(spacing: 6) {
                Text("●").foregroundStyle(Face.lampGreen).accessibilityHidden(true)
                Text("Plays · \(format)\(kbps.map { ", \($0) kbps" } ?? "")")
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - The station

    @ViewBuilder private var stationSection: some View {
        switch finding {
        case .idle:
            EmptyView()
        case .lookingUp(typed: true):
            askSection(busy: true)
        case .lookingUp(typed: false):
            HStack(spacing: 10) {
                ProgressView()
                Text("Looking it up in the FCC's list")
                    .font(.subheadline)
                    .foregroundStyle(Face.muted)
            }
            .accessibilityElement(children: .combine)
        case .asking:
            askSection(busy: false)
        case let .found(station):
            onTheDial(station)
        }
    }

    /// "Which station is this?": a call sign or name field and Find, which spins while the FCC is
    /// asked.
    private func askSection(busy: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Which station is this?")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                TextField("Call sign or name", text: $callSign)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($focus, equals: .callSign)
                    .onSubmit(findStation)
                    .onChange(of: callSign) { callSignNote = nil }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Face.shade, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Face.ink.opacity(0.25), lineWidth: 1))
                    .accessibilityLabel("Call sign or name")
                Button(action: findStation) {
                    ZStack {
                        Text("Find").opacity(busy ? 0 : 1)
                        if busy { ProgressView().tint(Face.face) }
                    }
                    .font(.body.weight(.bold))
                    .padding(.horizontal, 20)
                    .frame(minHeight: 48)
                    .foregroundStyle(Face.face)
                    .background(Face.ink, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .accessibilityLabel(busy ? "Looking it up in the FCC's list" : "Find the station")
            }
            if let callSignNote { message(callSignNote) }
        }
    }

    /// The "On the dial" card: the station, its frequency and town ("Internet radio" for an
    /// internet station, with a line saying why it is one), and "Change station".
    private func onTheDial(_ station: Station) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            label("On the dial")
            Text("\(station.name) · \(Self.mhz(station.frequency)) MHz · \(station.place)")
                .font(.title3.weight(.semibold))
                .accessibilityLabel("\(station.name), \(Self.mhz(station.frequency)) megahertz, \(station.place)")
            if station.isInternet {
                aside(Self.internetNote)
            }
            Button {
                callSign = ""
                callSignNote = nil
                addNote = nil
                finding = .asking
                focus = .callSign
            } label: {
                linkText("Change station")
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Face.shade, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .contain)
    }

    // MARK: - Add

    /// Add, or, when room is the one thing in the way, the offer in its place.
    @ViewBuilder private var addSection: some View {
        if let station = foundStation, model.stations.needsFullDial(toAdd: station, fullDial: fullDial.owned) {
            offer(station)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Button(action: add) {
                    Text("Add")
                        .font(.body.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(Face.face)
                        .background(Face.ink, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(foundStation.map { "Add \($0.callSign)" } ?? "Add")
                if let addNote { message(addNote) }
            }
        }
    }

    /// Two ways on, the same size: the full dial, and the free way that keeps the radio as it is,
    /// replacing the last station. The paid way never shows without the free one beside it.
    private func offer(_ station: Station) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your radio holds \(StationList.freeLimit) stations. To add \(station.name):")
            FullDialBuyButton(fullDial: fullDial, waiting: buyNote == .waiting, action: buy)
            // Each message sits by the control it is about; under the paid button, one at a time.
            if fullDial.shop == .noAnswer {
                message(FullDial.storeNoAnswer)
                Button {
                    askAgain()
                } label: {
                    linkText("Try again")
                }
                .buttonStyle(.plain)
            } else if let buyNote {
                switch buyNote {
                case .waiting: message(FullDial.waitingForApproval, in: Face.ink)   // not a failure
                case .failed: message(FullDial.notThrough)
                }
            }
            if let last = model.stations.last {
                Button {
                    addNote = nil
                    replacing = .last(old: last, new: station)
                } label: {
                    Text("Replace last station")
                        .font(.body.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(Face.ink)
                        .background(Face.shade, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Replace \(last.callSign), the last station")
            }
            if let addNote { message(addNote) }
            aside(fullDial.familyShared ? FullDial.terms + FullDial.familySharing : FullDial.terms)
            Button(action: restore) { linkText("Restore a purchase") }
                .buttonStyle(.plain)
            if let restoreNote { message(restoreNote) }
        }
    }

    // MARK: - The directory

    private var directoryButton: some View {
        Button { directoryShown = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Need help finding a station?")
                        .font(.body.weight(.semibold))
                    Text("Stations near you, at radio-browser.info")
                        .font(.subheadline)
                        .foregroundStyle(Face.muted)
                }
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
        .accessibilityHint("Opens a website")
    }

    // MARK: - About

    /// The way to the About card from here, in every state of the sheet, so the full dial can be
    /// had before the radio is full.
    private var aboutButton: some View {
        Button { aboutShown = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("About KW-101")
                        .font(.body.weight(.semibold))
                    Text("The full dial, and who makes the radio")
                        .font(.subheadline)
                        .foregroundStyle(Face.muted)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens About KW-101")
    }

    // MARK: - Notices

    /// Above "Need help finding a station?", so it is read before the tap: pasting is the way,
    /// browsing is a choice, and the directory is someone else's.
    private var directoryNote: some View { aside(Self.aboutDirectory) }

    /// The last thing on the sheet, in every state: the streams are not ours, and the person
    /// answers for the links they add.
    private var responsibilityNote: some View { aside(Self.responsibility) }

    // MARK: - Parts

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.footnote.weight(.bold))
            .tracking(1.4)
            .foregroundStyle(Face.muted)
            .accessibilityHidden(true)
    }

    /// A note in the muted ink. Every note on the sheet is this one size: the sheet's type runs
    /// title, station, body (fields and buttons), notes, and the capital labels, and nothing else.
    private func aside(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Face.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// A message under a field: why something did not work.
    private func message(_ text: String, in colour: Color = Face.lampRed) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// An underlined link, as "Change station" is.
    private func linkText(_ text: String) -> some View {
        Text(text)
            .font(.body.weight(.semibold))
            .underline()
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }

    private static func question(_ replacement: Replacement) -> String {
        switch replacement {
        case let .atFrequency(old, _): "\(old.callSign) is at \(mhz(old.frequency)). Replace it?"
        case let .last(old, new): "Replace \(old.callSign) with \(new.callSign)?"
        }
    }

    private static func mhz(_ frequency: Double) -> String { String(format: "%.1f", frequency) }

    private var foundStation: Station? {
        if case let .found(station) = finding { station } else { nil }
    }

    // MARK: - Actions

    /// Back to the empty sheet's state, keeping what is in the link field.
    private func reset() {
        work?.cancel()
        work = nil
        checkedLink = nil
        check = .idle
        finding = .idle
        callSign = ""
        callSignNote = nil
        addNote = nil
    }

    /// Checks the link in the field, unless it was just checked and did not fail ("Check it and
    /// try again" means the same link can be tried again).
    private func checkLink() {
        let text = link.trimmingCharacters(in: .whitespacesAndNewlines)
        var failed: Bool { if case .failed = check { true } else { false } }
        guard !text.isEmpty, text != checkedLink || failed else { return }
        reset()
        checkedLink = text
        guard let url = pastedLink(text) else {
            fail(Self.noAnswer)
            return
        }
        check = .checking
        work = Task {
            let result = await Self.checker.check(url)
            guard !Task.isCancelled, checkedLink == text else { return }
            switch result {
            case let .plays(stream, format, kbps, named):
                check = .plays(stream: stream, format: format, kbps: kbps)
                AccessibilityNotification.Announcement(
                    "Plays, \(format)\(kbps.map { ", \($0) kbps" } ?? "")").post()
                if let named {
                    await lookUp(named.callSign, stream: stream, typed: false)
                } else {
                    finding = .asking
                }
            case .webPage: fail(Self.webPage)
            case .insecure: fail(Self.insecure)
            case .noAnswer: fail(Self.noAnswer)
            case .unplayable: fail(Self.unplayable)
            }
        }
    }

    private func fail(_ message: String) {
        check = .failed(message)
        AccessibilityNotification.Announcement(message).post()
    }

    /// "Find": a typed call sign, normalised, is looked up with the FCC; anything else typed is
    /// the name of an internet station, and nothing is sent.
    private func findStation() {
        guard case let .plays(stream, _, _) = check else { return }
        guard let name = typedName(callSign) else {
            note(Self.typeACallSign)
            return
        }
        work?.cancel()
        guard let call = typedCallSign(name) else {
            found(internetStation(named: name, stream: stream))
            return
        }
        work = Task { await lookUp(call, stream: stream, typed: true) }
    }

    /// An internet station called `name`, at the dial's free spot.
    private func internetStation(named name: String, stream: URL) -> Station {
        .internet(named: name, frequency: model.stations.freeFrequency(), stream: stream)
    }

    private func found(_ station: Station) {
        finding = .found(station)
        focus = nil
        AccessibilityNotification.Announcement(
            "On the dial: \(station.name), \(Self.mhz(station.frequency)) megahertz, \(station.place)").post()
    }

    /// Looks `call` up with the FCC. A station the stream named that the FCC does not place asks
    /// "Which station is this?". A typed call sign the FCC does not list is an internet station
    /// (a typo shows as one, with the line saying it is not in the FCC's list); when the FCC does
    /// not answer, it says so.
    private func lookUp(_ call: String, stream: URL, typed: Bool) async {
        finding = .lookingUp(typed: typed)
        callSignNote = nil
        let result = await Self.checker.lookUp(callSign: call, stream: stream)
        guard !Task.isCancelled, case .plays(stream, _, _) = check else { return }
        switch result {
        case let .found(station):
            found(station)
        case .notFM:
            if typed {
                found(internetStation(named: call, stream: stream))
            } else {
                finding = .asking
            }
        case .noAnswer:
            finding = .asking
            if typed { note(Self.fccNoAnswer) }
        }
    }

    private func note(_ text: String) {
        callSignNote = text
        AccessibilityNotification.Announcement(text).post()
    }

    private func add() {
        guard !added, let station = foundStation else { return }
        addNote = nil
        settle(model.add(station, limit: StationList.room(fullDial: fullDial.owned)), of: station)
    }

    /// What follows an add or a replace of the last station: tuned when added, else why not.
    private func settle(_ outcome: AddOutcome, of station: Station) {
        switch outcome {
        case .added:
            tune(to: station)
        case .alreadyThere:
            refuse("\(station.callSign) is already on your dial.")
        case .full:
            // Without the full dial the offer is showing in Add's place (the purchase revoked
            // with the sheet open), and says it.
            if !model.stations.needsFullDial(toAdd: station, fullDial: fullDial.owned) { refuse(Self.full) }
        case let .frequencyTaken(by: taken):
            replacing = .atFrequency(old: taken, new: station)
        }
    }

    /// Replace in the alert. A refused replace leaves every station as it was.
    private func replace(_ replacement: Replacement) {
        guard !added else { return }
        switch replacement {
        case let .atFrequency(old, new):
            model.replace(old, with: new)
            tune(to: new)
        case let .last(_, new):
            settle(model.replaceLast(with: new), of: new)
        }
    }

    /// "Get the full dial": bought, the station goes on the dial as Add puts it there. Waiting
    /// and failed say so; cancelled says nothing.
    private func buy() {
        guard !added, !storeBusy, buyNote != .waiting else { return }
        storeBusy = true
        buyNote = nil
        storeWork = Task {
            let outcome = await Self.untouched { await fullDial.buy() }
            // Gone: the full dial keeps the purchase; the station is neither added nor kept.
            if Task.isCancelled { return }
            storeBusy = false
            switch outcome {
            case .bought:
                AccessibilityNotification.Announcement(FullDial.bought).post()
                add()
            case .waiting: say(.waiting, FullDial.waitingForApproval)
            case .failed: say(.failed, FullDial.notThrough)
            case .cancelled: break
            }
        }
    }

    /// "Restore a purchase": found, the offer gives way to Add by itself, as the sheet reads
    /// `fullDial.owned`, and the full dial is said to be yours; not found, or no answer from the
    /// App Store, it says so under the link; cancelled says nothing.
    private func restore() {
        guard !added, !storeBusy else { return }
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
    /// message does not change. Only here, so the sheet never brings it up by itself.
    /// One store call at a time, as with buy and restore.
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

    /// Runs a store call in a task of its own, so cancelling the sheet's task never reaches
    /// the full dial: a purchase goes on whether the sheet is open or shut.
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

    private func refuse(_ text: String) {
        addNote = text
        AccessibilityNotification.Announcement(text).post()
    }

    /// Closes the sheet and tunes to the station just put on the dial.
    private func tune(to station: Station) {
        added = true
        dismiss()
        model.wake()
        model.play(callSign: station.callSign, animated: !reduceMotion)
    }
}

/// Radio Browser's page, in Safari inside the app.
private struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
