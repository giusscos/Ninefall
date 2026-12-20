import Foundation
import Observation

/// Continue tokens. Free ones recharge (1 every 2 hours, up to 3); bought ones add on top
/// and may go past the cap. Plus owners get one free Continue every game on top of these.
struct ContinueWallet: Codable, Equatable {
    static let cap = 3
    static let rechargeInterval: TimeInterval = 2 * 60 * 60

    var count = ContinueWallet.cap
    /// When the next free Continue started charging; nil while at or above the cap.
    var chargingSince: Date?

    /// Adds every Continue that finished recharging by `now`.
    mutating func recharge(now: Date) {
        guard count < Self.cap else { chargingSince = nil; return }
        guard let start = chargingSince else { chargingSince = now; return }
        let earned = Int(now.timeIntervalSince(start) / Self.rechargeInterval)
        guard earned > 0 else { return }
        count = min(Self.cap, count + earned)
        chargingSince = count < Self.cap ? start.addingTimeInterval(Double(earned) * Self.rechargeInterval) : nil
    }

    /// Spends one Continue. Returns false if there are none.
    mutating func spend(now: Date) -> Bool {
        recharge(now: now)
        guard count > 0 else { return false }
        count -= 1
        if count < Self.cap && chargingSince == nil { chargingSince = now }
        return true
    }

    mutating func add(_ n: Int, now: Date) {
        recharge(now: now)
        count += n
        if count >= Self.cap { chargingSince = nil }
    }

    /// When the next free Continue arrives, or nil if none is charging.
    func nextRecharge() -> Date? {
        chargingSince.map { $0.addingTimeInterval(Self.rechargeInterval) }
    }
}

@Observable
final class Continues {
    private(set) var wallet: ContinueWallet
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "continues.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.data(forKey: Self.key), let w = try? JSONDecoder().decode(ContinueWallet.self, from: raw) {
            wallet = w
        } else {
            wallet = ContinueWallet()
        }
        refresh()
    }

    var count: Int { wallet.count }

    func refresh(now: Date = Date()) { mutate { $0.recharge(now: now) } }

    func spend(now: Date = Date()) -> Bool {
        var ok = false
        mutate { ok = $0.spend(now: now) }
        return ok
    }

    func add(_ n: Int, now: Date = Date()) { mutate { $0.add(n, now: now) } }

    private func mutate(_ change: (inout ContinueWallet) -> Void) {
        var w = wallet
        change(&w)
        guard w != wallet else { return }
        wallet = w
        if let raw = try? JSONEncoder().encode(w) { defaults.set(raw, forKey: Self.key) }
    }
}
