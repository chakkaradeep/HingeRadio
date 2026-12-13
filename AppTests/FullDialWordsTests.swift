import Testing
@testable import KW101

/// The words the Add sheet and the About card both show about the full dial.
@MainActor struct FullDialWordsTests {
    @Test func theSharedWordsAreTheAddSheets() {
        #expect(FullDial.waitingForApproval == "Waiting for approval. The dial opens up when the purchase is approved.")
        #expect(FullDial.notThrough == "The purchase did not go through. Try again.")
        #expect(FullDial.terms == "The full dial holds 20 stations. One payment, no subscription.")
        #expect(FullDial.familySharing == " Shared with your family through Family Sharing.")
    }
}
