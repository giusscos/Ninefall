import GameKit
import Observation
import UIKit

/// Game Center sign-in, score submission and the leaderboard screen.
/// Leaderboard IDs must match the ones created in App Store Connect (see DESIGN.md §9).
@Observable
final class GameCenter: NSObject {
    private(set) var isAuthenticated = false
    private(set) var playerName: String?

    static func leaderboardID(for mode: GameMode) -> String {
        "com.giusscos.ninefall.\(mode.rawValue.lowercased())"
    }

    /// Call once at launch. Game Center shows its own sign-in sheet if needed, once per session.
    func authenticate() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, _ in
            guard let self else { return }
            if let vc {
                Self.topViewController()?.present(vc, animated: true)
            }
            self.isAuthenticated = GKLocalPlayer.local.isAuthenticated
            self.playerName = self.isAuthenticated ? GKLocalPlayer.local.displayName : nil
        }
    }

    func submit(score: Int, mode: GameMode) {
        guard isAuthenticated, score > 0 else { return }
        Task {
            try? await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local,
                                                 leaderboardIDs: [Self.leaderboardID(for: mode)])
        }
    }

    /// Opens Game Center on the given mode's leaderboard (today's scores for Daily).
    func showLeaderboard(for mode: GameMode) {
        guard isAuthenticated else { authenticate(); return }
        let vc = GKGameCenterViewController(leaderboardID: Self.leaderboardID(for: mode),
                                            playerScope: .global,
                                            timeScope: mode == .daily ? .today : .allTime)
        vc.gameCenterDelegate = self
        Self.topViewController()?.present(vc, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive } ??
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}

extension GameCenter: GKGameCenterControllerDelegate {
    nonisolated func gameCenterViewControllerDidFinish(_ vc: GKGameCenterViewController) {
        Task { @MainActor in vc.dismiss(animated: true) }
    }
}
