import Foundation
import Testing
@testable import KW101

@MainActor
struct AboutTests {
    @Test func theVersionLineIsVersionThenBuild() {
        #expect(AppInfo.versionLine(version: "1.0", build: "1") == "1.0 (1)")
    }

    @Test func noAddressNoRows() {
        #expect(AppInfo.links(appStoreID: nil, support: nil, privacy: nil, terms: nil).isEmpty)
        #expect(AppInfo.links.isEmpty)        // today: every address is nil, so no row shows
    }

    @Test func eachAddressBringsItsRowInOrder() {
        let site = URL(string: "https://example.com/p")!
        #expect(AppInfo.links(appStoreID: nil, support: nil, privacy: site, terms: nil).map(\.title) == ["Privacy Policy"])
        let all = AppInfo.links(appStoreID: "123", support: site, privacy: site, terms: site)
        #expect(all.map(\.title) == ["Rate KW-101", "Support", "Privacy Policy", "Terms of Use"])
        #expect(all.map(\.symbol) == ["star", "questionmark.circle", "hand.raised", "doc.text"])
        #expect(all[0].url.absoluteString == "https://apps.apple.com/app/id123?action=write-review")
    }

    @Test func theDuoGetsItsOwnDescription() {
        let duo = AboutCard.pitch(hasHinge: true)
        #expect(duo.headline == "A pocket radio for a phone that folds.")
        #expect(duo.body == "Hold the phone half open and KW-101 is a pocket radio: the dial above the fold, the speaker and two thumbwheels below. You add the stations from their own websites, and a licensed station lands on the dial at its real frequency. Your stations stay on your phone.")
    }

    @Test func otherDevicesGetTheGeneralOne() {
        let other = AboutCard.pitch(hasHinge: false)
        #expect(other.headline == "A pocket radio with a real dial.")
        #expect(other.body == "KW-101 is drawn like a 1960s pocket radio: the dial on top, the speaker and two thumbwheels below. You add the stations from their own websites, and a licensed station lands on the dial at its real frequency. Your stations stay on your device.")
    }

    @Test func theStudioParagraphs() {
        #expect(AboutCard.studio == [
            "KW-101 is created and maintained by Axaily, an independent software studio focused on building small, well-considered tools.",
            "Axaily believes good software should feel calm, predictable, and respectful of attention. Tools should stay out of the way, do one thing well, and earn their place in your daily workflow.",
            "KW-101 reflects that approach: one radio, the stations you choose, and nothing in the way.",
        ])
    }
}
