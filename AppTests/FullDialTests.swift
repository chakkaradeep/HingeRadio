import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import KW101

/// `FullDial` against the local store file (`StoreKit/KW101.storekit`): no App Store account,
/// no network. One store is shared by every test, so they run one at a time; each starts from a
/// fresh session and fresh defaults, and leaves the store and the defaults empty when it ends.
/// A minute at most each, so a system prompt that never goes fails the test instead of waiting.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct FullDialTests {
    @Test func theStoreOffersTheFullDial() async throws {
        try await withStore { _ in
            let dial = FullDial(defaults: freshDefaults())
            await dial.askShop()
            #expect(dial.shop == .ready)
            #expect(dial.price == "$2.99")
            #expect(dial.familyShared)
        }
    }

    @Test func noProductIsNoAnswer() async throws {
        try await withStore { session in
            try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
            let dial = FullDial(defaults: freshDefaults())
            await dial.askShop()
            #expect(dial.shop == .noAnswer)
            #expect(dial.price == nil)
        }
    }

    @Test func aFailedAskKeepsTheProductItHas() async throws {
        try await withStore { session in
            let dial = FullDial(defaults: freshDefaults())
            await dial.askShop()
            try #require(dial.shop == .ready)
            try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
            await dial.askShop()
            #expect(dial.shop == .ready)
            #expect(dial.price == "$2.99")
        }
    }

    @Test func buyingUnlocksAndIsRemembered() async throws {
        try await withStore { _ in
            let defaults = freshDefaults()
            let dial = FullDial(defaults: defaults)
            await dial.askShop()
            #expect(await dial.buy() == .bought)
            #expect(dial.owned)
            #expect(defaults.bool(forKey: FullDial.ownedKey))
        }
    }

    @Test func aFailedPurchaseChangesNothing() async throws {
        try await withStore { session in
            let defaults = freshDefaults()
            let dial = FullDial(defaults: defaults)
            await dial.askShop()
            try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
            let outcome = await dial.buy()
            #expect(outcome == .failed)
            #expect(!dial.owned)
            #expect(!dial.buying)
            #expect(!defaults.bool(forKey: FullDial.ownedKey))
        }
    }

    /// Only a verified transaction counts.
    @Test func anUnverifiedPurchaseDoesNotCount() async throws {
        try await withStore { session in
            let defaults = freshDefaults()
            let dial = FullDial(defaults: defaults)
            await dial.askShop()
            try await session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
            #expect(await dial.buy() == .failed)
            #expect(!dial.owned)
            #expect(!defaults.bool(forKey: FullDial.ownedKey))
        }
    }

    @Test func ownedAtLaunch() async throws {
        try await withStore { session in
            try await session.buyProduct(identifier: FullDial.productID)
            let dial = FullDial(defaults: freshDefaults())
            dial.start()
            #expect(await until { dial.owned })
        }
    }

    @Test func aRefundTakesItBack() async throws {
        try await withStore { session in
            let defaults = freshDefaults()
            let dial = FullDial(defaults: defaults)
            dial.start()
            #expect(await dial.buy() == .bought)
            // A refund comes long after a purchase; one made the instant `buy()` returns can be
            // lost by the test store, so the purchase is let settle first.
            try #require(await storeLists(FullDial.productID))
            let transactions = session.allTransactions()
            try #require(transactions.count == 1)
            try session.refundTransaction(identifier: transactions[0].identifier)
            #expect(await until { !dial.owned })
            #expect(!defaults.bool(forKey: FullDial.ownedKey))
        }
    }

    @Test func askToBuyApprovedLaterUnlocks() async throws {
        try await withStore { session in
            session.askToBuyEnabled = true
            let dial = FullDial(defaults: freshDefaults())
            dial.start()
            #expect(await dial.buy() == .waiting)
            #expect(dial.waiting)
            #expect(!dial.owned)
            let pending = try #require(session.allTransactions().first { $0.pendingAskToBuyConfirmation })
            try session.approveAskToBuyTransaction(identifier: pending.identifier)
            #expect(await until { dial.owned })
            #expect(!dial.waiting)
        }
    }

    @Test func theRememberedAnswerShowsBeforeTheStoreAnswers() async throws {
        try await withStore { _ in
            let defaults = freshDefaults()
            defaults.set(true, forKey: FullDial.ownedKey)
            let dial = FullDial(defaults: defaults)
            #expect(dial.owned)
            dial.start()
            #expect(await until { !dial.owned })
        }
    }

    @Test func buyingTwiceAtOnceBuysOnce() async throws {
        try await withStore { session in
            let dial = FullDial(defaults: freshDefaults())
            await dial.askShop()
            async let a = dial.buy()
            async let b = dial.buy()
            let outcomes = await [a, b]
            #expect(outcomes.filter { $0 == .bought }.count == 1)
            #expect(outcomes.filter { $0 == .cancelled }.count == 1)
            #expect(session.allTransactions().count == 1)
        }
    }

    @Test func restoreFindsNothingThenFinds() async throws {
        try await withStore { session in
            let dial = FullDial(defaults: freshDefaults())
            #expect(await dial.restore() == .notFound)
            try await session.buyProduct(identifier: FullDial.productID)
            #expect(await dial.restore() == .found)
            #expect(dial.owned)
        }
    }

    @Test func restoreWithNoAnswerFromTheStore() async throws {
        try await withStore { session in
            try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .appStoreSync)
            let dial = FullDial(defaults: freshDefaults())
            #expect(await dial.restore() == .noAnswer)
            #expect(!dial.owned)
        }
    }

    @Test func restoreCancelledIsCancelled() async throws {
        try await withStore { session in
            try await session.setSimulatedError(.generic(.userCancelled), forAPI: .appStoreSync)
            let dial = FullDial(defaults: freshDefaults())
            #expect(await dial.restore() == .cancelled)
            #expect(!dial.owned)
        }
    }

    /// What the phone already knows is still true when the store does not answer.
    @Test func restoreWithNoAnswerStillFindsWhatThePhoneHas() async throws {
        try await withStore { session in
            try await session.buyProduct(identifier: FullDial.productID)
            try #require(await storeLists(FullDial.productID))                   // on the phone
            try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .appStoreSync)
            let dial = FullDial(defaults: freshDefaults())
            #expect(await dial.restore() == .found)
            #expect(dial.owned)
        }
    }
}

/// Runs `body` with a fresh session (US storefront and locale, so the price reads the same on any
/// machine), then, pass or fail, leaves the store empty: no transactions, no Ask to Buy, no
/// simulated errors, and no `FullDialTests` defaults.
@MainActor private func withStore(_ body: (SKTestSession) async throws -> Void) async throws {
    let session = try SKTestSession(configurationFileNamed: "KW101")
    session.resetToDefaultState(); session.clearTransactions(); session.disableDialogs = true
    session.storefront = "USA"
    session.locale = Locale(identifier: "en_US")
    var failure: (any Error)?
    do { try await body(session) } catch { failure = error }
    session.askToBuyEnabled = false
    try? await session.setSimulatedError(nil, forAPI: .loadProducts)
    try? await session.setSimulatedError(nil, forAPI: .purchase)
    try? await session.setSimulatedError(nil, forAPI: .verification)
    try? await session.setSimulatedError(nil, forAPI: .appStoreSync)
    session.clearTransactions()
    UserDefaults().removePersistentDomain(forName: defaultsName)
    if let failure { throw failure }
}

private let defaultsName = "FullDialTests"

private func freshDefaults() -> UserDefaults {
    UserDefaults().removePersistentDomain(forName: defaultsName)
    return UserDefaults(suiteName: defaultsName)!
}

/// Waits up to 5 s for the store to list `productID` among what is owned.
private func storeLists(_ productID: String) async -> Bool {
    for _ in 0..<100 {
        for await _ in Transaction.currentEntitlements(for: productID) { return true }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return false
}

/// Waits up to 5 s for `condition`, checking every 50 ms.
@MainActor private func until(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<100 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return condition()
}
