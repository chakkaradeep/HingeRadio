import SwiftUI
import RadioCore

/// The lid: the badge and the radio's name, the dial glass, then the station window with the frequency
/// and the power and tuned lamps. A long press on the badge opens "About the dial".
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

    /// The station name over the line under it; on the right the frequency over the power and
    /// tuned lamps. Switched off, the name and the line are empty (the unlit power lamp says it),
    /// and with no stations too (the glass says so), and keep their height so nothing moves. With
    /// no stations the frequency is dimmed as when off.
    private func window(_ display: Display) -> some View {
        let printed = Face.printed(em: em)
        let on = model.radio.powerOn
        let title = model.radio.hasStations ? display.title : ""
        let subtitle = model.radio.hasStations ? display.subtitle : ""
        return HStack(alignment: .firstTextBaseline, spacing: 0.8 * em) {
            VStack(alignment: .leading, spacing: 0.1 * em) {
                Text(title.isEmpty ? " " : title)
                    .font(.system(size: 1.25 * em, weight: .bold))
                    .tracking(-0.01 * 1.25 * em)
                    .minimumScaleFactor(0.75)
                Text(subtitle.isEmpty ? " " : subtitle)
                    .font(.system(size: 0.74 * em))
                    .foregroundStyle(Face.muted)
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityHidden(title.isEmpty && subtitle.isEmpty)
            VStack(alignment: .trailing, spacing: 0.1 * em) {
                HStack(alignment: .firstTextBaseline, spacing: 0.25 * em) {
                    Text(String(format: "%.1f", model.radio.tuning.frequency))
                        .font(.system(size: 1.25 * em, weight: .medium))
                        .monospacedDigit()
                        .contentTransition(.identity)
                    Text("MHz")
                        .printed(size: printed)
                        .foregroundStyle(Face.muted)
                }
                .opacity(on && model.radio.hasStations ? 1 : 0.35)
                .accessibilityElement(children: .combine)
                Lamps(powerOn: on, display: display, muting: model.muting, toggleMuting: model.toggleMuting, lampSize: 0.42 * em, glow: 0.3 * em,
                         labelSize: printed, spacing: 0.7 * em)
                    .frame(height: 0.74 * em * 1.2)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .contain)
    }
}
