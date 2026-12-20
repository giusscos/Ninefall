# Ninefall — Design Doc (v0.5)

Falling blocks on a sudoku board. Every square carries a digit 1–9. Fill a row, column or 3×3 box to clear it; fill it with **1–9 exactly once** and it's a **Sudoku**, worth 5×.

The hook: other "block sudoku" games borrow only the grid. Ninefall uses the numbers, so every placement is a spatial *and* a logic decision.

## 1. Board

- 9 columns × 9 rows play area, split into nine 3×3 boxes.
- 2 **danger rows** above the board. Pieces spawn there.
- **Top-out:** after a piece locks and clears resolve, any square left in the danger rows ends the game. A spawn that doesn't fit also ends it.

## 2. Pieces

- Polyominoes of 1–4 squares (11 shapes). Smaller shapes are more common:

  | Size | Shapes | Share |
  |---|---|---|
  | 1 | mono | 10% |
  | 2 | domino | 17% |
  | 3 | line, corner | 27% |
  | 4 | 7 shapes (line, square, T, L, J, S, Z) | 47% |

- No digit repeats within a piece.
- **Digit bias:** digits missing from rows that are 4–8 full get extra weight (+0.4 × squares filled), so Sudokus are reachable rather than lucky.
- **Placeable guarantee:** at spawn, a piece must have at least one **clean landing**: some rotation, digit order and column where it lands inside the board and no digit repeats in its row, column or box. If not, its digits are re-rolled (up to 24 tries), then it falls back to a single square. The player may still be cornered by height, but never by an impossible piece.

## 3. Player actions

| Action | Touch | Button |
|---|---|---|
| Move | drag sideways (1 column per ~0.85 cell) | ◀ ▶ (repeat on hold) |
| Rotate clockwise | tap board | ⟳ |
| Cycle digits (shift digits one step through the squares, same shape) | swipe up | ⇄ |
| Soft drop | drag down | ↓ (repeat) |
| Hard drop | flick down | ⤓ |
| Hold (once per piece) | — | tray |

Rotation tries offsets 0, ±1, ±2 sideways, then 1 up.
**Lock delay:** 0.5 s, reset by any successful move, rotation or digit cycle, at most 15 times.

## 4. Clearing

1. After a lock, check all 27 regions (9 rows, 9 columns, 9 boxes).
2. A region **qualifies** when it's full (in Expert mode it must also be a Sudoku).
3. All qualifying regions clear **at once**. A square shared by two regions clears once.
4. **Cleared rows collapse:** everything above shifts down. Column and box clears leave holes; nothing falls into them.

## 5. Scoring

| Event | Points |
|---|---|
| Full region | 90 |
| Sudoku region | 450 |
| Several regions in one lock | the sum above × number of regions |
| Combo (clears on back-to-back locks) | +50 × (combo − 1) |
| Everything above | × level |
| Soft drop | 1 per row |
| Hard drop | 2 per row |

Example: at level 2, a lock that clears one Sudoku row and one plain box scores (450 + 90) × 2 regions × 2 = **2,160**.

**Level** = 1 + regions cleared ÷ 8. **Gravity** starts at 1.3 s per row, gets 0.1 s faster each level, and bottoms out at 0.2 s.

## 6. Modes

| Mode | Gravity | Clears | Who it's for |
|---|---|---|---|
| **Classic** (default) | yes | any full region; Sudoku = 5× | the main game |
| **Zen** | none; you drop each piece yourself | any full region | relaxed, sudoku players |
| **Expert** | yes | Sudoku regions only | mastery; a full region with a repeat stays stuck until a crossing column or box clears it |
| **Daily** | yes | same as Classic | one shared challenge a day |

Each mode keeps its own best score; Daily keeps one per date. The last mode played is restored at launch.

**Daily rules.** The piece sequence comes from a seeded generator (SplitMix64, seed = **UTC** date as `yyyymmdd`, matching Game Center's daily leaderboard reset), so everyone gets the same pieces that day and a restart deals them again. To keep the sequence fixed, Daily turns off the digit bias and the placeable guarantee (§2), since both depend on the player's board.

## 7. Feel

- Colour per digit, so repeats are easy to spot at a glance.
- The landing preview tints a square red if its digit would repeat.
- Clears flash white; Sudokus flash gold with a ★ and throw more particles.
- **Sound** is synthesized in code, no audio files:
  - short ticks for moving and rotating, a two-note blip for cycling digits
  - a low thud on lock
  - a rising arpeggio on a clear (longer and brighter for a Sudoku), pitched up 2 semitones per combo step
  - a falling phrase on game over

  It uses the ambient audio session, so it respects the silent switch and mixes with the player's music.
- **Haptics:** light tap on lock, medium on a clear, success on a Sudoku or level up, error on game over.
- Sound, haptics and the repeat highlight can each be turned off in Settings; choices are saved.

## 8. Flow

- First launch shows a 3-page tutorial: blocks fall, fill to clear, 1–9 = Sudoku. It's reopened from Settings → How to play.
- Leaving the app pauses the game; it stays paused until the player taps Resume. There's also a pause button next to Settings.

## 9. Progress and sharing

- **Stats** (chart button): games, Sudokus, clears, best combo, plus games, best and average score per mode. Saved locally.
- **Daily streak:** consecutive UTC days with at least one finished Daily. Missing a day resets it; the best streak is kept.
- **Game over** shows NEW BEST, the Daily streak, a **Share** button and the mode's **Leaderboard**.
- **Share card:** an image plus text, spoiler-free like Wordle. Nine tiles, one lit per Sudoku: `🟥🟧🟨⬛️⬛️⬛️⬛️⬛️⬛️`.
- **Game Center:** sign-in at launch; each finished game's score goes to its mode's leaderboard.

  | Leaderboard ID | Type in App Store Connect |
  |---|---|
  | `com.giusscos.ninefall.classic` | Classic, high score |
  | `com.giusscos.ninefall.zen` | Classic, high score |
  | `com.giusscos.ninefall.expert` | Classic, high score |
  | `com.giusscos.ninefall.daily` | **Recurring**, 1 day, starts 00:00 UTC, high score |

  These have to be created in App Store Connect (an app record is needed first); until then scores are submitted but go nowhere.

## 10. To find out in playtests

- Do players buy Continues, or wait for the recharge? Is 2 hours right?

- Is 9 rows tall enough with gravity, or do we need 10–11 visible rows (rows above 9 not counting for columns)?
- Do players use digit cycling, or should rotation also cycle digits?
- Is Expert fun or just punishing? Maybe allow a repeated row to clear for no points.
- Should columns and boxes also collapse?

- Does the Daily need a single scored attempt (first run counts) to feel special?

## 11. Roadmap

- **Phase 2 (MVP), done:**
  - settings and best scores saved between launches
  - pause on leaving the app
  - synthesized sound
  - first-run tutorial
  - app icon, generated by `Tools/make_icon.swift`
  - Daily mode
- **Phase 3 (retention), done:** Game Center leaderboards (one per mode plus Daily), Daily streak, share card, stats.
- **Phase 4 (launch): done.** Continues, Plus, themes, Daily archive, privacy manifest, App Store listing and screenshots (see §12). Left for the developer: App Store Connect records, TestFlight.

## 12. Money

No ads and no tracking. Play is always free.

- **Continues.** When a game tops out (Classic, Zen, Expert), the player can continue once: the top three rows and the danger rows clear and play resumes. A Continue comes from:
  - the wallet: 3 free, +1 every 2 hours up to 3 (bought ones stack above the cap and don't charge);
  - Plus, which gives one free Continue every game;
  - a pack: `com.giusscos.ninefall.continues10`, consumable, 10 for €0.99.
- The Daily has no Continues, so every player gets the same puzzle.
- **Ninefall Plus:** `com.giusscos.ninefall.plus`, non-consumable, €2.99, Family Sharing. It adds a free Continue every game, the Daily archive (last 30 days; these games don't count for streaks or leaderboards) and the Forest, Plum and Graphite board themes.
- Stats and leaderboards record a game only when it really ends, after the continue offer.
- Code: `Game/Continues.swift` (wallet), `Services/Store.swift` (StoreKit 2), `UI/PlusViews.swift`; local testing with `Ninefall/Ninefall.storekit`, set in the scheme.
