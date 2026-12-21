# Ninefall — App Store listing (v1.0)

Paste into App Store Connect. Character limits are in brackets.

## App information

- **Name** [30]: `Ninefall Puzzle` (15). The name under the icon on the Home Screen stays "Ninefall"
- **Subtitle** [30]: `Falling blocks, sudoku rules` (28)
- **Bundle ID:** `com.giusscos.ninefall`
- **SKU:** `ninefall-ios`
- **Apple ID:** 6849987656 (created 2026-12-20, https://appstoreconnect.apple.com/apps/6849987656)
- **Primary category:** Games → Puzzle. **Secondary:** Games → Board
- **Age rating:** 4+ (no objectionable content, no web access, no user content)
- **Price:** Free, with in-app purchases
- **Devices:** iPhone only for 1.0 (runs on iPad in iPhone mode)

## Promotional text [170]

New every day: the Daily puzzle deals the same pieces to every player worldwide. Keep your streak alive and climb the leaderboard.

## Description [4000]

Numbered blocks fall onto a sudoku board. Fill a row, column or 3×3 box to clear it, and fill it with every digit from 1 to 9 exactly once for a SUDOKU worth five times the points.

Every drop is a quick puzzle: where does it fit, and which digits does it need? Rotate pieces, shift their digits around, hold one for later, and chain clears into combos.

FOUR WAYS TO PLAY
• Classic: the falling-block rush, faster every level
• Zen: no timer; place each piece at your own pace
• Expert: only perfect 1–9 regions clear
• Daily: one shared puzzle a day, the same pieces for everyone

MADE FOR SHORT SESSIONS
• Learn it in 30 seconds with the built-in guide
• Red outlines warn you when a digit is already used
• Pauses itself when you leave the app

KEEP GOING
• Continues clear the top of the board when you top out. Get 3 free, recharging every 2 hours
• Game Center leaderboards for every mode, plus a daily one
• Daily streaks, stats and a spoiler-free result card to share

NINEFALL PLUS (one-time purchase)
• A free Continue every game
• The Daily archive: replay the last 30 Dailies
• Extra board themes: Forest, Plum and Graphite
No ads. No subscription. No account needed.

## Keywords [100]

`number,drop,brain,logic,daily,grid,9x9,math,digits,casual,offline,zen,combo,stack,game,tiles,cube`
(97). Words already in the name or subtitle (puzzle, sudoku, blocks, falling, rules) are left out: Apple searches those anyway. Don't use competitor or trademarked game names; App Review rejects them.

## What's New (1.0)

First release.

## URLs (required; to fill in)

- **Support URL:** ______ (a simple page with a contact email is enough)
- **Privacy Policy URL:** ______ (see the text below)
- **Marketing URL** (optional): ______

## App Privacy ("nutrition label")

**Data Not Collected.** Ninefall has no analytics, ads or accounts. Scores and stats stay on the device. Game Center and purchases are handled by Apple under Apple's own privacy policy, so they aren't declared. `PrivacyInfo.xcprivacy` is included (UserDefaults, reason CA92.1).

### Privacy policy text (host this at the Privacy Policy URL)

> **Ninefall Privacy Policy**
> Ninefall does not collect, store or share any personal data. Game progress, settings and statistics are saved only on your device. If you sign in to Game Center, your scores are sent to Apple's Game Center service and handled under Apple's privacy policy. Purchases are processed by Apple; we never see your payment details. The app contains no ads, analytics or tracking. Questions: ______ (contact email).

## In-app purchases (created 2026-12-20: Plus 6849987804, 10 Continues 6849988051)

| Reference name | Product ID | Type | Price | Display name | Description |
|---|---|---|---|---|---|
| Ninefall Plus | `com.giusscos.ninefall.plus` | Non-consumable, Family Sharing on (permanent, turned on 2026-12-21) | $2.99 base | Ninefall Plus | Free Continue each game, Daily archive, board themes. |
| 10 Continues | `com.giusscos.ninefall.continues10` | Consumable | $0.99 base | 10 Continues | 10 Continues to keep a great game going. |

Each IAP needs a review screenshot: use a screenshot of the Plus screen (Settings → Get Ninefall Plus) and of the "Keep going?" screen.

## Game Center leaderboards (created 2026-12-20)

See DESIGN.md §9: `com.giusscos.ninefall.classic`, `.zen`, `.expert` (classic, high score) and `.daily` (recurring, every 1 day from 00:00 UTC). Enable Game Center on the app version page and attach all four.

## Notes for App Review

> Ninefall needs no account or login. To see the in-app purchases: open Settings (slider icon, top right) → "Get Ninefall Plus"; "10 Continues" is offered on the "Keep going?" screen after a game ends in Classic, Zen or Expert mode, once the 3 free Continues are used. Restore Purchases is in Settings. Game Center is optional.

## Screenshots

`AppStore/screenshots/iphone-6.9/1-4.png` (1320×2868, the 6.9" size App Store Connect scales for every iPhone). To regenerate: `Tools/screenshots.sh`.
