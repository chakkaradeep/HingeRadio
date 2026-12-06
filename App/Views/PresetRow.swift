import RadioCore
import SwiftUI

/// The preset row, under the speaker on the plates: a slot with a notch per station in
/// the order they were added, each station's call sign printed under its notch, and a "＋" key at
/// the end that opens the Add sheet. The knob sits on the station the needle is locked on, and on
/// none between stations. Tapping a position tunes to it; a long press offers to remove it. Past
/// the room there is, the positions scroll sideways and the "＋" key stays put. With no stations
/// the row is one wide key, "＋ Add a station".
///
/// VoiceOver reads the positions as a "Station" picker, with a "Remove" action for each station,
/// and the "＋" key as an "Add a station" button.
struct PresetRow: View {
    let model: RadioModel
    let em: CGFloat
    let onAdd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The station a long press (or VoiceOver's action) offers to remove.
    @State private var removing: Station?
    /// The station last tapped: the knob goes straight to it, without stopping on the stations
    /// the needle passes on the way. Forgotten once the glide is over (`Self.glideTime`).
    @State private var tapped: String?
    /// The position the scroll view keeps in sight.
    @State private var inSight: String?

    /// The height of the slot the knob runs in.
    static func track(em: CGFloat) -> CGFloat { max(26, 0.7 * em) }

    /// The whole row's height: the slot, and the call signs under it.
    static func height(em: CGFloat) -> CGFloat { max(44, 1.45 * track(em: em) + Face.printed(em: em) * 1.2) }

    /// The narrowest a position gets before the row scrolls: a touch target, and room for a call
    /// sign at the printed size.
    private static func narrowest(em: CGFloat) -> CGFloat { max(44, 4 * Face.printed(em: em)) }

    /// Longer than the preset glide (0.35 s), so the knob does not hop to a station passed on the
    /// way before the needle lands.
    private static let glideTime = Duration.milliseconds(600)

    var body: some View {
        Group {
            if model.stations.presets.isEmpty {
                addKey(wide: true)
            } else {
                HStack(alignment: .top, spacing: 0.4 * em) {
                    positions
                    addKey(wide: false)
                }
            }
        }
        .frame(height: Self.height(em: em))
        .confirmationDialog("Remove a station", isPresented: Binding(get: { removing != nil },
                                                                    set: { if !$0 { removing = nil } }),
                            titleVisibility: .hidden, presenting: removing) { station in
            Button("Remove \(station.callSign)", role: .destructive) {
                model.remove(callSign: station.callSign)
            }
        }
    }

    // MARK: - Positions

    /// Where the knob is: the station last tapped while its glide runs, else the locked station.
    private var knob: String? {
        let presets = model.stations.presets
        if let tapped, presets.contains(where: { $0.callSign == tapped }) { return tapped }
        guard let locked = model.radio.lockToShow?.callSign,
              presets.contains(where: { $0.callSign == locked }) else { return nil }
        return locked
    }

    private var positions: some View {
        let presets = model.stations.presets
        let size = Face.printed(em: em)
        let track = Self.track(em: em)
        let knob = knob
        return GeometryReader { proxy in
            let room = proxy.size.width
            let slot = max(Self.narrowest(em: em), room / CGFloat(presets.count))
            let fits = slot * CGFloat(presets.count) <= room + 0.5
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(presets) { station in
                        position(station, slot: slot, size: size, track: track, lit: station.callSign == knob)
                            .id(station.callSign)
                    }
                }
                .scrollTargetLayout()
                .background(alignment: .top) {
                    // The slot the knob runs in, the length of the positions.
                    Capsule()
                        .fill(Face.shade)
                        .overlay(Capsule().strokeBorder(Face.ink.opacity(0.25), lineWidth: 1))
                        .frame(height: track)
                }
                .overlay(alignment: .topLeading) {
                    if let index = presets.firstIndex(where: { $0.callSign == knob }) {
                        knobView(track: track, width: min(slot - 8, 1.6 * track))
                            .position(x: slot * (CGFloat(index) + 0.5), y: track / 2)
                            .transition(.opacity)
                    }
                }
                .frame(minWidth: room, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(fits)
            .scrollPosition(id: $inSight, anchor: .center)
            .onAppear { inSight = knob }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.15), value: knob)
        .onChange(of: knob) { _, knob in
            guard let knob else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { inSight = knob }
        }
        .task(id: tapped) {
            guard tapped != nil else { return }
            // A newer tap cancels this wait; it must not forget the newer tap.
            do { try await Task.sleep(for: Self.glideTime) } catch { return }
            tapped = nil
        }
        .accessibilityRepresentation {
            Picker("Station", selection: Binding(get: { knob }, set: { callSign in
                if let callSign { play(callSign) }
            })) {
                ForEach(presets) { station in
                    Text(station.callSign).tag(Optional(station.callSign))
                }
            }
            .accessibilityActions {
                ForEach(presets) { station in
                    Button("Remove \(station.callSign)") { removing = station }
                }
            }
        }
    }

    /// One position: its notch in the slot and its call sign under it, the full height of the row
    /// a touch target. A finger coming down wakes the sound engine, so the lock click is not lost.
    private func position(_ station: Station, slot: CGFloat, size: CGFloat, track: CGFloat, lit: Bool) -> some View {
        VStack(spacing: 0) {
            Circle()
                .fill(Face.ink.opacity(0.3))
                .frame(width: 4, height: 4)
                .frame(height: track)
            Text(station.callSign)
                .printed(size: size)
                .foregroundStyle(lit ? Face.ink : Face.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: max(slot - 4, 0))
                .padding(.top, 0.45 * track)
            Spacer(minLength: 0)
        }
        .frame(width: slot)
        .frame(maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { play(station.callSign) }
        .onLongPressGesture(minimumDuration: 0.5) {
            removing = station
        } onPressingChanged: { pressing in
            if pressing { model.wake() }
        }
    }

    private func knobView(track: CGFloat, width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: track / 2 - 3)
            .fill(Face.ink)
            .overlay {
                // Grip lines on the knob.
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { _ in
                        Rectangle().fill(Face.face.opacity(0.5)).frame(width: 1, height: 0.45 * track)
                    }
                }
            }
            .frame(width: width, height: track - 6)
            .allowsHitTesting(false)
    }

    private func play(_ callSign: String) {
        tapped = callSign
        model.wake()
        model.play(callSign: callSign, animated: !reduceMotion)
    }

    // MARK: - The "＋" key

    /// "＋" at the end of the row, or with no stations the one wide "＋ Add a station" key. The
    /// key shows the slot's height; the whole height of the row takes the tap.
    private func addKey(wide: Bool) -> some View {
        let track = Self.track(em: em)
        let keyHeight = wide ? max(track, 0.9 * em) : track
        return Button(action: onAdd) {
            Group {
                if wide {
                    Text("＋ Add a station")
                        .font(.system(size: max(15, 0.5 * em), weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 0.6 * em)
                        .foregroundStyle(Face.face)
                        .frame(maxWidth: .infinity)
                        .frame(height: keyHeight)
                        .background(Face.ink, in: Capsule())
                } else {
                    Text("＋")
                        .font(.system(size: 0.75 * track, weight: .bold))
                        .foregroundStyle(Face.ink)
                        .frame(width: max(44, 1.6 * track), height: keyHeight)
                        .background(Face.shade, in: Capsule())
                        .overlay(Capsule().strokeBorder(Face.ink.opacity(0.25), lineWidth: 1))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add a station")
    }
}

/// Stands in for the Add sheet until it is built.
struct AddStationPlaceholder: View {
    var body: some View {
        Text("Add a station")
            .font(.title2.bold())
            .presentationDetents([.medium])
    }
}
