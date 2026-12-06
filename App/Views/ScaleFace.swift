import SwiftUI
import RadioCore

/// Ticks, numbers, station dots and the needle, filling its frame with a 0.7 em inset each side.
/// The dial glass on the top half draws the whole band with it. With no stations there are no
/// dots, and the glass carries `NoStationsMessage` over the scale.
struct ScaleFace: View {
    let model: RadioModel
    let em: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let inset = 0.7 * em
        GeometryReader { proxy in
            let width = max(proxy.size.width - 2 * inset, 0)
            let height = proxy.size.height
            ZStack(alignment: .topLeading) {
                scale(width: width, height: height, inset: inset)
                    .frame(width: proxy.size.width, height: height)
                marks(width: width, height: height, inset: inset)
                    .frame(width: proxy.size.width, height: height)
                Capsule()
                    .fill(Face.needle)
                    .frame(width: 2, height: height * 0.92)
                    .offset(x: inset + model.radio.tuning.needle * width - 1, y: height * 0.04)
            }
        }
    }

    /// A tick at each whole MHz from 88 to 108, taller with a number every 4 MHz.
    /// Where the stretched scale squeezes two numbers together, the later one is left out.
    private func scale(width: CGFloat, height: CGFloat, inset: CGFloat) -> some View {
        let dialScale = model.radio.scale
        let numberSize = 0.62 * em
        let numberGap = 2.6 * numberSize      // three monospaced digits plus a space
        return Canvas { context, _ in
            var lastNumberX = -CGFloat.infinity
            for mhz in 88...108 {
                let major = mhz % 4 == 0
                let x = inset + dialScale.position(forFrequency: Double(mhz)) * width
                let tickHeight = height * (major ? 0.26 : 0.14)
                let tickBottom = height * (1 - 0.34)
                context.fill(Path(CGRect(x: x - 0.5, y: tickBottom - tickHeight, width: 1, height: tickHeight)),
                             with: .color(Face.ink.opacity(major ? 0.9 : 0.45)))
                if major, x - lastNumberX >= numberGap {
                    lastNumberX = x
                    let number = Text("\(mhz)")
                        .font(.system(size: numberSize, design: .monospaced))
                        .foregroundStyle(Face.muted)
                    context.draw(number, at: CGPoint(x: x, y: height * (1 - 0.08)), anchor: .bottom)
                }
            }
        }
    }

    /// One dot per mark: orange for the candidate, struck through when dead. No labels; not tappable.
    /// Each dot is its station (identified by call sign): as stations are added and removed, dots
    /// fade and grow in and slide to their new places (with Reduce Motion they only fade). A
    /// change while the app is away is made at once, or it would play out when the app is back.
    private func marks(width: CGFloat, height: CGFloat, inset: CGFloat) -> some View {
        let dot = 0.4 * em
        let candidate = model.radio.powerOn ? model.radio.tuning.candidate?.callSign : nil
        let y = height * 0.16
        let full = width + 2 * inset
        let arrival = model.radio.isSuspended ? nil : Self.arrival
        return ZStack {
            ForEach(model.radio.scale.marks, id: \.station.callSign) { mark in
                let dead = model.radio.dead.contains(mark.station.callSign)
                let x = inset + mark.position * width
                Circle()
                    .fill(mark.station.callSign == candidate ? Face.needle : Face.ink)
                    .frame(width: dot, height: dot)
                    .overlay {
                        if dead {
                            Rectangle().fill(Face.ink).frame(width: dot * 2, height: 1.5)
                        }
                    }
                    .opacity(dead ? 0.3 : 1)
                    .position(x: x, y: y)
                    .animation(reduceMotion ? nil : arrival, value: mark.position)
                    .transition(reduceMotion
                        ? AnyTransition.opacity
                        : .opacity.combined(with: .scale(scale: 0.01, anchor: UnitPoint(
                            x: full > 0 ? x / full : 0, y: 0.16))))
            }
        }
        .animation(arrival, value: model.radio.scale.marks)
        .allowsHitTesting(false)
    }

    private static let arrival = Animation.easeOut(duration: 0.25)
}

/// "No stations yet", centred on an empty dial glass (the half-open dial and the tall dial): a
/// small label in the plate's printed lettering, on a strip of the face colour so the ticks and
/// the needle pass behind it. Not dimmed with the glass, so it reads with the radio off too.
struct NoStationsMessage: View {
    let em: CGFloat

    var body: some View {
        let size = Face.printed(em: em)
        Text("No stations yet")
            .printed(size: size)
            .textCase(.uppercase)
            .foregroundStyle(Face.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 0.9 * size)
            .padding(.vertical, 0.5 * size)
            .background(Face.face, in: Capsule())
            .overlay(Capsule().strokeBorder(Face.ink.opacity(0.15), lineWidth: 1))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
    }
}
