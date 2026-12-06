import SwiftUI
import RadioCore

/// A small pilot lamp set into the face. Unlit, a pale recessed dot with a thin ring. Lit, a domed
/// lens: brightest just above centre, deeper at the rim, a pinpoint of reflection and a soft glow
/// on the face around it. `level` 0 is unlit, 1 fully lit, between is dim.
struct LampLight: View {
    let color: Color
    let level: Double
    let size: CGFloat
    /// The glow's blur radius at full light.
    let glow: CGFloat

    var body: some View {
        ZStack {
            // The recess: shaded, darker toward the top where the rim overhangs it.
            Circle()
                .fill(Face.shade)
                .overlay(
                    Circle().fill(LinearGradient(colors: [Face.ink.opacity(0.16), Face.ink.opacity(0)],
                                                 startPoint: .top, endPoint: .center))
                )
            // The lens.
            Circle()
                .fill(RadialGradient(colors: [color.mix(with: .white, by: 0.35), color, color.mix(with: Face.ink, by: 0.3)],
                                     center: UnitPoint(x: 0.42, y: 0.38),
                                     startRadius: 0, endRadius: 0.6 * size))
                .opacity(level)
            // A pinpoint of reflection, only on a lit lens.
            Ellipse()
                .fill(.white.opacity(0.7 * level))
                .frame(width: 0.3 * size, height: 0.2 * size)
                .offset(x: -0.14 * size, y: -0.2 * size)
                .blur(radius: 0.04 * size)
            Circle()
                .strokeBorder(Face.ink.opacity(0.28 - 0.12 * level), lineWidth: 1)
        }
        .frame(width: size, height: size)
        .background {
            Circle()
                .fill(color.opacity(0.55 * level * level))
                .frame(width: size, height: size)
                .blur(radius: glow)
        }
        .accessibilityHidden(true)
    }
}

/// The three lamps with their printed names: POWER, red while the radio is on, TUNED, green while
/// a station is playing and pulsing dimly green while it tunes in, and MUTING, amber while the
/// static is silenced and the radio is on. MUTING is also a button: a tap on its light or its name
/// switches it, with the radio on or off. VoiceOver reads "Power, on/off", "Tuned, <station>",
/// "Tuning in, <station>" or "Not tuned", and "Muting, on/off" as a button.
struct Lamps: View {
    let powerOn: Bool
    let display: Display
    let muting: Bool
    let toggleMuting: () -> Void
    let lampSize: CGFloat
    let glow: CGFloat
    let labelSize: CGFloat
    var spacing: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Never wider than the width offered: the given sizes first, then tighter spacing, then a
        // smaller label and lamp as well.
        ViewThatFits(in: .horizontal) {
            row(spacing: spacing, lampSize: lampSize, glow: glow, labelSize: labelSize)
            row(spacing: 0.5 * spacing, lampSize: lampSize, glow: glow, labelSize: labelSize)
            row(spacing: 0.5 * spacing, lampSize: 0.8 * lampSize, glow: 0.8 * glow, labelSize: 0.8 * labelSize)
        }
        .animation(.easeOut(duration: 0.18), value: powerOn)
        .animation(.easeOut(duration: 0.18), value: muting)
        .animation(.easeOut(duration: 0.25), value: display.lamp)
    }

    private func row(spacing: CGFloat, lampSize: CGFloat, glow: CGFloat, labelSize: CGFloat) -> some View {
        HStack(spacing: spacing) {
            lamp(name: "POWER", lit: powerOn, lampSize: lampSize, labelSize: labelSize) {
                LampLight(color: Face.lampRed, level: powerOn ? 1 : 0, size: lampSize, glow: glow)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Power")
            .accessibilityValue(powerOn ? "on" : "off")

            lamp(name: "TUNED", lit: display.lamp != .off, lampSize: lampSize, labelSize: labelSize) {
                tunedLamp(lampSize: lampSize, glow: glow)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tunedLabel)
            .accessibilityValue(display.lamp == .off ? "" : display.title)

            Button(action: toggleMuting) {
                // The label is printed in ink whenever muting is on, even with the radio off.
                lamp(name: "MUTING", lit: muting, lampSize: lampSize, labelSize: labelSize) {
                    LampLight(color: Face.lampAmber, level: muting && powerOn ? 1 : 0, size: lampSize, glow: glow)
                }
                // A tap area of at least 44 pt, grown out and then taken back so the row keeps its size.
                .padding(.vertical, tapPadding(lampSize: lampSize, labelSize: labelSize))
                .contentShape(Rectangle())
                .padding(.vertical, -tapPadding(lampSize: lampSize, labelSize: labelSize))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Muting")
            .accessibilityValue(muting ? "on" : "off")
            .accessibilityAddTraits(.isButton)
        }
    }

    /// What each side of the MUTING lamp grows by to reach 44 pt tall; its width is past 44 already.
    private func tapPadding(lampSize: CGFloat, labelSize: CGFloat) -> CGFloat { max(0, (44 - min(lampSize, labelSize * 1.2)) / 2) }

    private var tunedLabel: String {
        switch display.lamp {
        case .locked: "Tuned"
        case .seeking: "Tuning in"
        case .off: "Not tuned"
        }
    }

    @ViewBuilder private func tunedLamp(lampSize: CGFloat, glow: CGFloat) -> some View {
        switch display.lamp {
        case .locked:
            LampLight(color: Face.lampGreen, level: 1, size: lampSize, glow: glow)
        case .seeking where !reduceMotion:
            // A slow dim breath while the station connects.
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
                LampLight(color: Face.lampGreen, level: 0.2 + 0.25 * (0.5 - 0.5 * cos(2 * .pi * phase)),
                          size: lampSize, glow: glow)
            }
        case .seeking:
            LampLight(color: Face.lampGreen, level: 0.35, size: lampSize, glow: glow)
        case .off:
            LampLight(color: Face.lampGreen, level: 0, size: lampSize, glow: glow)
        }
    }

    private func lamp(name: String, lit: Bool, lampSize: CGFloat, labelSize: CGFloat, @ViewBuilder light: () -> some View) -> some View {
        HStack(spacing: 0.55 * lampSize) {
            light()
            Text(name)
                .printed(size: labelSize)
                .foregroundStyle(lit ? Face.ink : Face.muted)
                .fixedSize()
        }
    }
}
