import RadioCore
import SwiftUI
import UIKit

/// The preset row, under the speaker on the plates: a "＋" key at the start that opens the Add
/// sheet, then a slot with a notch per station in the order they were added, each station's call
/// sign (or internet station's name) printed under its notch. Each position is as wide as its
/// label needs, so the slot is as long as its stations and grows to the right as they are
/// added. A row a little too wide for its room fits all the same: the wider positions give up
/// some of their room and their labels shrink a little, never under 65% of their size
/// (`presetSlots`). The knob sits on the station the needle is locked on, and on none between
/// stations. Tapping a position tunes to it; a long press offers to remove it. Past the room
/// there is, the positions scroll sideways under a slot that stays whole, fading out at an end
/// where there are more, and the "＋" key stays put. With no stations the row is one wide key,
/// "＋ Add a station".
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
    /// The position the scroll view keeps in sight.
    @State private var inSight: String?
    /// Whether, scrolled, there are positions out of sight before and after the ones shown.
    @State private var more = More()

    private struct More: Equatable {
        var before = false
        var after = false
    }

    /// The height of the slot the knob runs in.
    static func track(em: CGFloat) -> CGFloat { max(26, 0.7 * em) }

    /// The whole row's height: the slot, and the call signs under it.
    static func height(em: CGFloat) -> CGFloat { max(44, 1.45 * track(em: em) + Face.printed(em: em) * 1.2) }

    /// The width one position wants: a touch target, and room for its label (a call sign, or an
    /// internet station's name) at the printed size with a little air either side, up to 9
    /// letters' room; past that the label shrinks. The slot grows by one of these per station, so
    /// a single station makes a short slot, not one stretched across the plate.
    private static func slot(em: CGFloat, label: String) -> CGFloat {
        let size = Face.printed(em: em)
        return max(44, 5 * size, min(labelWidth(label, size: size) + 1.2 * size, 9 * size))
    }

    /// The narrowest a position gets to make the row fit without scrolling: a touch target, five
    /// letters' room, and its label at 65% of the printed size with a little air (a label
    /// already shrinks to 60% where its slot is capped).
    private static func slotFloor(em: CGFloat, label: String) -> CGFloat {
        let size = Face.printed(em: em)
        return max(44, 5 * size, labelWidth(label, size: 0.65 * size) + 0.6 * size)
    }

    private static func labelWidth(_ label: String, size: CGFloat) -> CGFloat {
        let font = UIFont.systemFont(ofSize: size, weight: .bold)
        return ceil((label as NSString).size(withAttributes: [.font: font, .kern: 0.12 * size]).width)
    }

    /// How far the positions fade out at an end of a scrolled row where there are more.
    private static func fade(em: CGFloat) -> CGFloat { 2 * Face.printed(em: em) }

    var body: some View {
        Group {
            if model.stations.presets.isEmpty {
                addKey(wide: true)
            } else {
                HStack(alignment: .top, spacing: 0.4 * em) {
                    addKey(wide: false)
                    positions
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

    /// Where the knob is: the preset a glide is landing on (so it goes straight there, without
    /// stopping on the stations the needle passes), else the locked station.
    private var knob: String? {
        let presets = model.stations.presets
        if let landing = model.landingCallSign, presets.contains(where: { $0.callSign == landing }) {
            return landing
        }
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
            let slots = presetSlots(wants: presets.map { Double(Self.slot(em: em, label: $0.callSign)) },
                                    floors: presets.map { Double(Self.slotFloor(em: em, label: $0.callSign)) },
                                    room: Double(room))
                .map { CGFloat($0) }
            let fits = slots.reduce(0, +) <= room + 0.5
            let fade = Self.fade(em: em)
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(Array(presets.enumerated()), id: \.element.callSign) { index, station in
                        position(station, slot: slots[index], size: size, track: track,
                                 lit: station.callSign == knob)
                            .id(station.callSign)
                    }
                }
                .scrollTargetLayout()
                .background(alignment: .top) {
                    // The slot the knob runs in, the length of the positions; scrolled, it is
                    // drawn whole under the scroll view instead.
                    if fits { slotView(track: track) }
                }
                .overlay(alignment: .topLeading) {
                    if let index = presets.firstIndex(where: { $0.callSign == knob }) {
                        knobView(track: track, width: min(slots[index] - 8, 1.6 * track))
                            .position(x: slots[..<index].reduce(0, +) + slots[index] / 2, y: track / 2)
                            .transition(.opacity)
                    }
                }
                .frame(minWidth: room, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(fits)
            .onScrollGeometryChange(for: More.self) { geometry in
                let offset = geometry.contentOffset.x
                return More(before: offset > 1,
                            after: offset + geometry.containerSize.width < geometry.contentSize.width - 1)
            } action: { _, now in
                more = now
            }
            .mask {
                // An end where there are more fades out, so a cut label reads as more that way.
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: fade)
                        .opacity(!fits && more.before ? 1 : 0)
                        .background(Color.black.opacity(!fits && more.before ? 0 : 1))
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: fade)
                        .opacity(!fits && more.after ? 1 : 0)
                        .background(Color.black.opacity(!fits && more.after ? 0 : 1))
                }
            }
            .background(alignment: .top) {
                if !fits { slotView(track: track) }
            }
            .scrollPosition(id: $inSight, anchor: .center)
            .onAppear { inSight = knob }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.15), value: knob)
        .onChange(of: knob) { _, knob in
            guard let knob else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { inSight = knob }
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

    /// The slot the knob runs in.
    private func slotView(track: CGFloat) -> some View {
        Capsule()
            .fill(Face.shade)
            .overlay(Capsule().strokeBorder(Face.ink.opacity(0.25), lineWidth: 1))
            .frame(height: track)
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
        model.wake()
        model.play(callSign: callSign, animated: !reduceMotion)
    }

    // MARK: - The "＋" key

    /// "＋" at the start of the row, or with no stations the one wide "＋ Add a station" key. The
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
