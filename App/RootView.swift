import SwiftUI
import UIKit

/// Lays out each pose: in flex the dial on the half above the fold and the plate on the half
/// below; in book the standby face in two panels either side of the fold; in tent and shut the
/// standby face on the outer screen, or, shut with the inner screen still lit, on the inner
/// screen's upper half in portrait or left panel in landscape; in flat the tall dial, upright or
/// on its side.
struct RootView: View {
    let model: RadioModel
    let fullDial: FullDial
    @State private var aboutShown = false
    /// The Add sheet, opened from the preset row's "＋" in flex and flat. Held here so it stays open
    /// as the phone moves between those two poses.
    @State private var addShown = false
    @State private var windowHeight: CGFloat = 0

    /// How much taller than its detent a sheet shows (its margins, the space under the window),
    /// measured on the simulator.
    private static let sheetExtra: CGFloat = 8

    var body: some View {
        // Read here, not only inside the sheet's closure, so that the body runs again once the
        // window is measured and the closure it hands the sheet sees the measured height.
        let aboutHeight = max(windowHeight / 2 - Face.foldClearance - Self.sheetExtra, 0)
        // The outer reader keeps to the safe area, so it can say where the safe area is; the inner
        // one ignores it, so the faces get the whole screen, and inside it the safe area reads zero.
        GeometryReader { safe in
            GeometryReader { proxy in
                let size = proxy.size
                let insets = faceInsets(safe: safe.safeAreaInsets)
                Group {
                    switch model.radio.pose {
                    case .flat:
                        FlatView(model: model, about: { aboutShown = true }, add: { addShown = true })
                    case .shut where model.screen == .inner:
                        // Nearly closed with the inner screen still lit: the standby face on the
                        // half or panel clear of the fold.
                        if model.landscape {
                            panels(size: size, insets: insets) {
                                StandbyView(model: model, twoPanels: false)
                            } right: {
                                Spacer(minLength: 0)
                            }
                        } else {
                            halves(size: size, insets: insets) {
                                StandbyView(model: model, twoPanels: false)
                            } bottom: {
                                Spacer(minLength: 0)
                            }
                        }
                    case .book:
                        StandbyView(model: model, twoPanels: true)
                    case .tent:
                        StandbyView(model: model, twoPanels: false)
                    case .shut:
                        // Folded shut, on the outer screen: the only face where a tap on the name
                        // changes station.
                        StandbyView(model: model, twoPanels: false, folded: true)
                    case .flex:
                        let em = Face.em(forWidth: size.width)
                        halves(size: size, insets: insets) {
                            DialView(model: model, em: em) { aboutShown = true }
                        } bottom: {
                            PlateView(model: model, em: em) { addShown = true }
                        }
                    }
                }
                .environment(\.faceInsets, insets)
            }
            .ignoresSafeArea()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                windowHeight = size.height
                model.window(width: size.width, height: size.height)
            }
        }
        .background(Face.face)
        .preferredColorScheme(.light)
        .statusBarHidden()
        .hingeReadings(into: model)
        .sheet(isPresented: $aboutShown) {
            // The height is worked out from the upright fold: half the window less the fold's clear
            // band. On its side the fold is vertical, so the card simply covers the lower part.
            AboutCard(fullDial: fullDial, hasHinge: model.hasHinge)
                .presentationDetents([.height(aboutHeight)])
        }
        .sheet(isPresented: $addShown) {
            AddStationSheet(model: model, fullDial: fullDial)
                .presentationDetents([.large])
        }
        // The card and the Add sheet are for the poses with a dial: they go when the phone leaves
        // them.
        .onChange(of: model.radio.pose) { _, pose in
            if pose != .flex, pose != .flat {
                aboutShown = false
                addShown = false
            }
        }
        .onChange(of: model.radio.isLive, initial: true) { _, live in
            UIApplication.shared.isIdleTimerDisabled = live
        }
    }

    /// The safe area the faces keep to. On a phone with no hinge it is the real one, so nothing
    /// sits under the Dynamic Island or the home indicator. Once a hinge reading arrives (the
    /// iPhone Duo) it is zero: the Duo's faces were laid out and checked on the phone that way,
    /// and the outer screen keeps clear of its camera by its own margins (`StandbyView`).
    private func faceInsets(safe: EdgeInsets) -> EdgeInsets {
        model.hasHinge ? EdgeInsets() : safe
    }

    /// The inner screen's layout: one view on the half above the fold and one on the half below.
    /// The halves split the whole screen, not the safe area; each keeps to the safe area on its
    /// own outer edge and leaves a clear band at the fold.
    private func halves(size: CGSize, insets: EdgeInsets,
                        @ViewBuilder top: () -> some View,
                        @ViewBuilder bottom: () -> some View) -> some View {
        VStack(spacing: 0) {
            top()
                .padding(EdgeInsets(top: insets.top, leading: insets.leading,
                                    bottom: Face.foldClearance, trailing: insets.trailing))
                .frame(width: size.width, height: size.height / 2)
                .clipped()
            VStack(spacing: 0) { bottom() }
                .padding(EdgeInsets(top: Face.foldClearance, leading: insets.leading,
                                    bottom: insets.bottom, trailing: insets.trailing))
                .frame(width: size.width, height: size.height / 2)
                .clipped()
        }
    }

    /// The inner screen in landscape: one view on the panel left of the fold and one on the
    /// panel right of it, split like `halves` but down the middle.
    private func panels(size: CGSize, insets: EdgeInsets,
                        @ViewBuilder left: () -> some View,
                        @ViewBuilder right: () -> some View) -> some View {
        HStack(spacing: 0) {
            left()
                .padding(EdgeInsets(top: insets.top, leading: insets.leading,
                                    bottom: insets.bottom, trailing: Face.foldClearance))
                .frame(width: size.width / 2, height: size.height)
                .clipped()
            HStack(spacing: 0) { right() }
                .padding(EdgeInsets(top: insets.top, leading: Face.foldClearance,
                                    bottom: insets.bottom, trailing: insets.trailing))
                .frame(width: size.width / 2, height: size.height)
                .clipped()
        }
    }
}
