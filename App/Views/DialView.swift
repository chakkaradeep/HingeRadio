import SwiftUI
import RadioCore

/// The lid: the badge and the radio's name, the dial glass, then the station window with the frequency
/// and the power, tuned and muting lamps. A long press on the badge opens "About the dial".
struct DialView: View {
    let model: RadioModel
    let em: CGFloat
    /// Opens "About the dial", from a long press on the badge or the VoiceOver action.
    let about: () -> Void

    var body: some View {
        let display = model.display
        VStack(alignment: .leading, spacing: 0.6 * em) {
            header(display)
            glass
                .opacity(model.radio.powerOn ? 1 : 0.35)
                .overlay {
                    // Not dimmed with the glass when off: it is the only thing to read.
                    if !model.radio.hasStations { NoStationsMessage(em: em) }
                }
            window(display)
        }
        .padding(EdgeInsets(top: 0.9 * em, leading: 1.1 * em, bottom: 0.4 * em, trailing: 1.1 * em))
        .foregroundStyle(Face.ink)
        .animation(.easeOut(duration: 0.3), value: model.radio.powerOn)
    }

    // MARK: - Header

    private func header(_ display: Display) -> some View {
        let size = 0.72 * em
        return HStack(alignment: .firstTextBaseline, spacing: 0.6 * size) {
            BadgeView(height: 1.3 * em)
                .accessibilityElement()
                .accessibilityLabel("Hinge Radio")
                .accessibilityAction(named: "About the dial", about)
                .onLongPressGesture(perform: about)
            Spacer(minLength: 0)
            // The radio's name, printed; the badge already says it to VoiceOver.
            Text("HINGE RADIO")
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityHidden(true)
        }
        .font(.system(size: size, weight: .bold))
        .tracking(0.12 * size)
    }

    // MARK: - Glass

    private var glass: some View {
        ScaleFace(model: model, em: em)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Face.shade, in: RoundedRectangle(cornerRadius: 0.7 * em))
            .clipShape(RoundedRectangle(cornerRadius: 0.7 * em))
    }

    // MARK: - Window

    /// Two rows that share no column width. Row one: the station name, then the frequency.
    /// Row two: the line under the name, then the three lamps. VoiceOver reads the name, the line,
    /// the frequency, then the lamps. So the name competes only with the
    /// frequency, however wide the lamps are. Switched off, the name and the line are empty (the
    /// unlit power lamp says it), and with no stations too (the glass says so), and keep their
    /// height so nothing moves. With no stations the frequency is dimmed as when off.
    private func window(_ display: Display) -> some View {
        let printed = Face.printed(em: em)
        let on = model.radio.powerOn
        let title = model.radio.hasStations ? display.title : ""
        let subtitle = model.radio.hasStations ? display.subtitle : ""
        return VStack(spacing: 0.1 * em) {
            HStack(alignment: .firstTextBaseline, spacing: 0.8 * em) {
                Text(title.isEmpty ? " " : title)
                    .font(.system(size: 1.25 * em, weight: .bold))
                    .tracking(-0.01 * 1.25 * em)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(title.isEmpty)
                    .accessibilitySortPriority(4)
                HStack(alignment: .firstTextBaseline, spacing: 0.25 * em) {
                    Text(String(format: "%.1f", model.radio.tuning.frequency))
                        .font(.system(size: 1.25 * em, weight: .medium))
                        .monospacedDigit()
                        .contentTransition(.identity)
                    Text("MHz")
                        .printed(size: printed)
                        .foregroundStyle(Face.muted)
                }
                .fixedSize()
                .opacity(on && model.radio.hasStations ? 1 : 0.35)
                .accessibilityElement(children: .combine)
                .accessibilitySortPriority(2)
            }
            HStack(spacing: 0.8 * em) {
                Text(subtitle.isEmpty ? " " : subtitle)
                    .font(.system(size: 0.74 * em))
                    .foregroundStyle(Face.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(subtitle.isEmpty)
                    .accessibilitySortPriority(3)
                Lamps(powerOn: on, display: display, muting: model.muting, toggleMuting: model.toggleMuting,
                      lampSize: 0.42 * em, glow: 0.3 * em, labelSize: printed, spacing: 0.7 * em)
                    .frame(height: 0.74 * em * 1.2)
                    // The lamps are offered their full width first; the line under the name gives way.
                    .layoutPriority(1)
                    .accessibilitySortPriority(1)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
