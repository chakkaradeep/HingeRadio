import Foundation
import Observation
import os
import StoreKit

/// Whether the full dial is owned, and the one product that buys it. The only code that talks to the store.
@MainActor @Observable final class FullDial {
    static let productID = "kw101.fulldial"
    /// The last answer, kept so an owner is not shown the offer before the store answers.
    static let ownedKey = "KW101FullDial"

    enum Shop: Equatable { case asking, ready, noAnswer }
    enum BuyOutcome: Equatable { case bought, cancelled, waiting, failed }

    private(set) var owned: Bool
    /// `.asking` until the product has been asked for.
    private(set) var shop: Shop = .asking
    private(set) var buying = false
    /// Ask to Buy: a purchase is waiting for approval. Clears when the full dial arrives.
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

    /// Asks the store for the product again ("Try again").
    func askShop() async {
        #if DEBUG
        if pin != nil { return }
        #endif
        if shop != .ready { shop = .asking }
        product = try? await Product.products(for: [Self.productID]).first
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

    /// Syncs with the App Store, then says whether the full dial is owned.
    func restore() async -> Bool {
        #if DEBUG
        if pin != nil { return owned }
        #endif
        try? await AppStore.sync()
        await readEntitlements()
        return owned
    }

    /// Finishes the transaction, then reads afresh what is owned: a refund or a revoked family
    /// share shows only there.
    private func handle(_ verification: VerificationResult<Transaction>) async {
        switch verification {
        case .verified(let transaction), .unverified(let transaction, _):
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
