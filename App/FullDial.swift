import Foundation
import Observation
import os
import RadioCore
import StoreKit

/// Whether the full dial is owned, and the one product that buys it. The only code that talks to the store.
@MainActor @Observable final class FullDial {
    static let productID = "kw101.fulldial"
    /// The last answer, kept so an owner is not shown the offer before the store answers.
    static let ownedKey = "KW101FullDial"

    enum Shop: Equatable { case asking, ready, noAnswer }
    enum BuyOutcome: Equatable { case bought, cancelled, waiting, failed }
    /// `.cancelled` when the person turned the Apple Account prompt away: nothing to say.
    enum RestoreOutcome: Equatable { case found, notFound, noAnswer, cancelled }

    /// Words both the Add sheet and the About card say, written once.
    static let noPurchase = "No purchase found for this Apple Account."
    static let storeNoAnswer = "The App Store did not answer."
    static let bought = "The full dial is yours. Room for \(StationList.limit) stations."
    static let waitingForApproval = "Waiting for approval. The dial opens up when the purchase is approved."
    static let notThrough = "The purchase did not go through. Try again."
    static let terms = "The full dial holds \(StationList.limit) stations. One payment, no subscription."
    static let familySharing = " Shared with your family through Family Sharing."

    private(set) var owned: Bool
    /// `.asking` until the product has been asked for.
    private(set) var shop: Shop = .asking
    private(set) var buying = false
    /// Ask to Buy: a purchase is waiting for approval. Clears when the full dial arrives. No view
    /// reads it: the Add sheet shows waiting from `buy()`'s outcome, as StoreKit sends nothing
    /// when Ask to Buy is declined.
    private(set) var waiting = false

    /// The store's own price text; nil unless `shop == .ready`.
    var price: String? {
        guard shop == .ready else { return nil }
        #if DEBUG
        if case .free(let price?) = pin { return price }
        #endif
        return product?.displayPrice
    }

    /// Whether one purchase covers the family; false with no product.
    var familyShared: Bool {
        #if DEBUG
        if case .free(_?) = pin { return true }
        #endif
        return product?.isFamilyShareable ?? false
    }

    private var product: Product?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var started = false
    /// Listens to `Transaction.updates`. Holds the dial weakly and is cancelled with it.
    @ObservationIgnored private var listener: Task<Void, Never>?
    /// The restore in flight, so a second one waits for its answer.
    @ObservationIgnored private var restoring: Task<RestoreOutcome, Never>?
    @ObservationIgnored private let log = Logger(subsystem: "KW101", category: "store")

    #if DEBUG
    /// Debug builds only, from the launch arguments: `-KW101FullDialPin owned` or
    /// `-KW101FullDialPin free`, and with `free`, `-KW101FullDialPrice '<text>'`. A pinned dial
    /// never asks the store.
    private enum Pin { case owned, free(price: String?) }
    @ObservationIgnored private let pin: Pin?
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        owned = defaults.bool(forKey: Self.ownedKey)
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "KW101FullDialPin") {
        case "owned":
            pin = .owned
            owned = true
            shop = .noAnswer
        case "free":
            let price = UserDefaults.standard.string(forKey: "KW101FullDialPrice")
            pin = .free(price: price)
            owned = false
            shop = price == nil ? .noAnswer : .ready
        default:
            pin = nil
        }
        #endif
    }

    deinit {
        listener?.cancel()
    }

    /// Once: reads what is owned, asks for the product, and listens to the store for the app's life.
    func start() {
        guard !started else { return }
        started = true
        #if DEBUG
        if pin != nil { return }
        #endif
        listener = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                await self.handle(update)
            }
        }
        Task { [weak self] in
            await self?.readEntitlements()
            await self?.askShop()
        }
    }

    /// Asks the store for the product again ("Try again"). A product already held is kept when
    /// the store does not answer.
    func askShop() async {
        #if DEBUG
        if pin != nil { return }
        #endif
        if shop != .ready { shop = .asking }
        if let asked = try? await Product.products(for: [Self.productID]).first { product = asked }
        shop = product == nil ? .noAnswer : .ready
        if product == nil { log.notice("STORE no answer") }
    }

    /// `.cancelled` at once while another buy is in flight.
    func buy() async -> BuyOutcome {
        guard !buying else { return .cancelled }
        #if DEBUG
        if case .free(_?) = pin {
            owned = true                        // for this run only, not saved
            return .bought
        }
        if pin != nil { return .failed }
        #endif
        buying = true
        defer { buying = false }
        if product == nil { await askShop() }
        guard let product else { return .failed }
        let result: Product.PurchaseResult
        do {
            result = try await product.purchase()
        } catch {
            return .failed
        }
        switch result {
        case .success(let verification):
            await handle(verification)
            return owned ? .bought : .failed
        case .pending:
            waiting = true
            return .waiting
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .failed
        }
    }

    /// Syncs with the App Store, then says whether the full dial is owned. No answer or a cancel
    /// says so, unless the phone already holds the purchase. One at a time: a second call while
    /// one is in flight gets the first one's answer, and the App Store is asked once.
    func restore() async -> RestoreOutcome {
        #if DEBUG
        if pin != nil { return owned ? .found : .notFound }
        #endif
        if let restoring { return await restoring.value }
        let work = Task { await syncAndRead() }
        restoring = work
        let outcome = await work.value
        restoring = nil
        return outcome
    }

    /// The App Store's sync, then a fresh read. Owned is `.found` whatever the sync said.
    private func syncAndRead() async -> RestoreOutcome {
        var notOwned: RestoreOutcome = .notFound
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            notOwned = .cancelled
        } catch {
            log.notice("STORE no answer")
            notOwned = .noAnswer
        }
        await readEntitlements()
        return owned ? .found : notOwned
    }

    /// Finishes the transaction. A verified, unrevoked one for the full dial counts at once, with
    /// no read after it that a slow store could turn back. Anything else is followed by a fresh
    /// read of what is owned: a refund or a revoked family share shows only there.
    private func handle(_ verification: VerificationResult<Transaction>) async {
        switch verification {
        case .verified(let transaction):
            await transaction.finish()
            if transaction.productID == Self.productID, transaction.revocationDate == nil {
                setOwned(true)
                return
            }
        case .unverified(let transaction, _):
            await transaction.finish()
        }
        await readEntitlements()
    }

    /// Only a verified, unrevoked transaction for the full dial counts, the family's shared one included.
    private func readEntitlements() async {
        var found = false
        for await entitlement in Transaction.currentEntitlements(for: Self.productID) {
            if case .verified(let transaction) = entitlement, transaction.revocationDate == nil {
                found = true
            }
        }
        setOwned(found)
    }

    private func setOwned(_ value: Bool) {
        owned = value
        if value { waiting = false }
        defaults.set(value, forKey: Self.ownedKey)
        log.notice("STORE \(value ? "owned" : "free", privacy: .public)")
    }
}
