import RadioCore
import SafariServices
import SwiftUI

/// The Add sheet: paste a station's own stream link, see that it plays, find the station in the
/// FCC's list (or, for a station the FCC does not list, give it a name: an internet station, at a
/// free spot on the dial), and add it to the dial. Set in the radio's colours, in text styles, as the About
/// card is.
struct AddStationSheet: View {
    let model: RadioModel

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
    /// Why Add did not add, under the button.
    @State private var addNote: String?
    /// The station Add would put in another's place, while the person decides.
    @State private var replacing: Replacement?
    @State private var directoryShown = false
    /// True once a station has gone on the dial: the sheet is closing, and Add does nothing more.
    @State private var added = false
    /// The check or lookup in flight; a new one cancels it.
    @State private var work: Task<Void, Never>?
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

    private struct Replacement { let old: Station, new: Station }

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
        .alert(replacing.map { "\($0.old.callSign) is at \(Self.mhz($0.old.frequency)). Replace it?" } ?? "",
               isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }),
               presenting: replacing) { replacement in
            Button("Replace", role: .destructive) {
                guard !added else { return }
                model.replace(replacement.old, with: replacement.new)
                tune(to: replacement.new)
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $directoryShown) {
            SafariView(url: DirectoryLink.url)
                .ignoresSafeArea()
        }
        .onDisappear { work?.cancel() }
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
            aside(Self.note)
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
                Text("Change station")
                    .font(.body.weight(.semibold))
                    .underline()
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Face.shade, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .contain)
    }

    // MARK: - Add

    private var addSection: some View {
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
    private func message(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Face.lampRed)
            .fixedSize(horizontal: false, vertical: true)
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
        switch model.add(station) {
        case .added:
            tune(to: station)
        case .alreadyThere:
            refuse("\(station.callSign) is already on your dial.")
        case .full:
            refuse("Your radio is full. Remove a station first.")
        case let .frequencyTaken(by: taken):
            replacing = Replacement(old: taken, new: station)
        }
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
