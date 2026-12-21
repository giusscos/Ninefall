import SwiftUI

struct ContentView: View {
    @State private var game = Game()
    @State private var feedback = Feedback()
    @State private var stats = Stats()
    @State private var gameCenter = GameCenter()
    @State private var continues: Continues
    @State private var store: Store
    @State private var offerContinue = false
    @State private var showPlus = false
    @AppStorage("theme") private var themeRaw = Palette.Theme.midnight.rawValue
    @State private var showStats = false
    @State private var summary: GameSummary?
    @State private var shareImage: Image?
    @State private var isNewBest = false
    @State private var showSettings = false
    @State private var showTutorial = false
    @State private var tutorialAfterSettings = false
    @State private var tutorialStartPage = 0
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let c = Continues()
        _continues = State(initialValue: c)
        _store = State(initialValue: Store(continues: c))
    }

    /// Plus themes fall back to Midnight without Plus.
    private var activeTheme: Palette.Theme {
        let chosen = Palette.Theme(rawValue: themeRaw) ?? .midnight
        return chosen.needsPlus && !store.isPlus ? .midnight : chosen
    }

    var body: some View {
        let _ = (Palette.theme = activeTheme)
        ZStack {
            Palette.color(Palette.background).ignoresSafeArea()

            GeometryReader { geo in
                // A wide window (open iPhone Duo, iPad in landscape) puts the HUD and controls
                // beside the board, so the board can use the full height.
                if geo.size.width > geo.size.height * 1.25 {
                    wideLayout(geo.size)
                } else {
                    tallLayout.frame(maxWidth: .infinity)
                }
            }

            if game.isGameOver || (game.isPaused && !showSettings && !showTutorial && !showStats) {
                Color.black.opacity(0.5).ignoresSafeArea()
                    .allowsHitTesting(false)      // keep the header buttons usable
                    .transition(.opacity)
                Group {
                    if game.isGameOver && offerContinue {
                        continueOverlay
                    } else if game.isGameOver {
                        gameOverOverlay
                    } else {
                        pauseOverlay
                    }
                }
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.25), value: game.isGameOver)
        .animation(.snappy(duration: 0.25), value: game.isPaused)
        .sheet(isPresented: $showSettings, onDismiss: {
            if tutorialAfterSettings {
                tutorialAfterSettings = false
                openTutorial()
            } else {
                game.isPaused = false
            }
        }) {
            SettingsView(game: game, feedback: feedback, store: store, themeRaw: $themeRaw,
                         showTutorial: {
                             tutorialAfterSettings = true
                             showSettings = false
                         },
                         playDaily: { date in
                             game.startDaily(date: date)
                             showSettings = false
                         })
            .gameSheetPresentation()
        }
        .fullScreenCover(isPresented: $showTutorial) {
            TutorialView(startPage: tutorialStartPage) {
                tutorialStartPage = 0
                hasSeenTutorial = true
                showTutorial = false
                game.isPaused = false
            }
        }
        .sheet(isPresented: $showStats, onDismiss: { if !game.isGameOver { game.isPaused = false } }) {
            StatsView(stats: stats, gameCenter: gameCenter)
                .gameSheetPresentation()
        }
        .sheet(isPresented: $showPlus) {
            PlusView(store: store).gameSheetPresentation()
        }
        .id(activeTheme)
        .onAppear {
            let fb = feedback
            game.onEvent = { event in
                fb.handle(event)
                if event == .gameOver { handleGameOver() }
            }
            #if DEBUG
            if let scene = Screenshots.scene {
                if scene == Screenshots.tutorialScene {
                    tutorialStartPage = 2
                    openTutorial()
                } else if scene == Screenshots.plusScene {
                    hasSeenTutorial = true
                    Screenshots.stage(1, game)
                    showPlus = true
                } else if scene == Screenshots.continueScene {
                    hasSeenTutorial = true
                    while continues.spend() {}          // show the pack offer and the recharge timer
                    Screenshots.topOut(game)
                } else {
                    hasSeenTutorial = true
                    Screenshots.stage(scene, game)
                }
                return
            }
            #endif
            gameCenter.authenticate()
            store.start()
            if !hasSeenTutorial { openTutorial() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app pauses; coming back waits for the player to tap Resume.
            if phase != .active && !game.isGameOver { game.isPaused = true }
            if phase == .active { continues.refresh() }
        }
    }

    private func handleGameOver() {
        if game.canContinue {
            continues.refresh()
            offerContinue = true
        } else {
            finishGame()
        }
    }

    private func useContinue() {
        guard store.isPlus || continues.spend() else { return }
        offerContinue = false
        game.continueGame()
    }

    /// The game is really over: count it, post it, build the share card.
    private func finishGame() {
        offerContinue = false
        let counts = !game.isArchiveDaily
        isNewBest = counts ? stats.record(game) : false
        if counts { gameCenter.submit(score: game.score, mode: game.mode) }
        let s = GameSummary(mode: game.mode, date: game.dailyDate, score: game.score, sudokus: game.sudokus,
                            regions: game.regionsCleared, maxCombo: game.maxCombo, streak: stats.todayStreak)
        summary = s
        shareImage = ShareCardView.render(s)
    }

    private func openTutorial() {
        game.isPaused = true
        showTutorial = true
    }

    private var modeLabel: String {
        guard game.mode == .daily else { return game.mode.title.uppercased() }
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.timeZone = Game.utcCalendar.timeZone
        return "\(game.mode.title) \(game.dailyDate.formatted(style))".uppercased()
    }

    private var continueOverlay: some View {
        VStack(spacing: 14) {
            Text("Keep going?").font(GameStyle.font(30, .black)).textCase(.uppercase)
            scoreLine
            Text("A Continue clears the top three rows.")
                .font(GameStyle.font(14, .medium)).foregroundStyle(GameStyle.dim)
                .multilineTextAlignment(.center)

            VStack(spacing: 10) {
                if store.isPlus {
                    Button { useContinue() } label: {
                        Label("Continue · free with Plus", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.game)
                } else if continues.count > 0 {
                    Button { useContinue() } label: {
                        Label("Continue · \(continues.count) left", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.game)
                } else {
                    if let next = continues.wallet.nextRecharge() {
                        TimelineView(.periodic(from: .now, by: 30)) { context in
                            let wait = Duration.seconds(max(0, next.timeIntervalSince(context.date)))
                                .formatted(.units(allowed: [.hours, .minutes], width: .narrow))
                            Label("Next free Continue in \(wait)", systemImage: "clock")
                                .font(GameStyle.font(13, .bold)).foregroundStyle(GameStyle.dim)
                        }
                    }
                    if let price = store.price(Store.continues10ID) {
                        Button {
                            guard let pack = store.continuesPack else { return }
                            Task {
                                await store.buy(pack)
                                if continues.count > 0 { useContinue() }
                            }
                        } label: {
                            Text("Get \(Store.continuesPerPack) Continues · \(price)")
                        }
                        .buttonStyle(.game)
                        .disabled(store.state == .purchasing)
                    }
                    Button { showPlus = true } label: {
                        Label("Plus: a free Continue every game", systemImage: "sparkles")
                    }
                    .buttonStyle(.game(.gold, compact: true))
                }

                Button("End game") { finishGame() }
                    .buttonStyle(.game(.secondary, compact: true))
            }
            .padding(.top, 6)
        }
        .gameCard()
    }

    private var scoreLine: some View {
        Text(game.score.formatted())
            .font(GameStyle.font(44, .heavy))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private var pauseOverlay: some View {
        VStack(spacing: 6) {
            Text("Paused").font(GameStyle.font(34, .black)).textCase(.uppercase).tracking(2)
            Text(modeLabel).font(GameStyle.font(13, .heavy)).tracking(1).foregroundStyle(GameStyle.dim)
            Button { game.isPaused = false } label: {
                Label("Resume", systemImage: "play.fill")
            }
            .buttonStyle(.game)
            .padding(.top, 16)
        }
        .gameCard()
    }

    private var tallLayout: some View {
        VStack(spacing: 10) {
            HStack {
                titleView
                Spacer()
                headerButtons
            }
            .padding(.horizontal, 16)
            HStack(alignment: .top) {
                PiecePreview(title: "Hold", piece: game.held)
                Spacer()
                scoreBlock
                Spacer()
                PiecePreview(title: "Next", piece: game.next.first)
            }
            .padding(.horizontal, 16)

            board

            ControlsBar(game: game)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: 820)       // iPad: keep the HUD and controls close to the board
    }

    private func wideLayout(_ size: CGSize) -> some View {
        let side = min(300, max(200, size.width * 0.24))
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 16) {
                titleView
                scoreBlock.frame(maxWidth: .infinity)
                PiecePreview(title: "Hold", piece: game.held, large: true)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                ControlsBar(game: game, group: .move)
            }
            .frame(width: side)

            board

            VStack(alignment: .trailing, spacing: 16) {
                headerButtons.frame(height: 30)
                PiecePreview(title: "Next", piece: game.next.first, large: true)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                ControlsBar(game: game, group: .drop)
            }
            .frame(width: side)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var board: some View {
        MetalBoardView(game: game)
            .overlay(alignment: .top) { bannerView }
    }

    private var titleView: some View {
        Text(verbatim: "NINEFALL")
            .font(.system(size: 22, weight: .black, design: .rounded))
            .tracking(3)
            .foregroundStyle(.white)
    }

    private var headerButtons: some View {
        HStack(spacing: 0) {
            Button {
                game.isPaused.toggle()
            } label: {
                Image(systemName: game.isPaused ? "play.fill" : "pause.fill").font(.title3)
            }
            .accessibilityLabel(game.isPaused ? Text("Resume") : Text("Pause"))
            .disabled(game.isGameOver)
            .padding(.trailing, 14)
            Button {
                if !game.isGameOver { game.isPaused = true }
                showStats = true
            } label: {
                Image(systemName: "chart.bar.fill").font(.title3)
            }
            .accessibilityLabel("Stats")
            .padding(.trailing, 14)
            Button {
                game.isPaused = true
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3").font(.title3)
            }
            .accessibilityLabel("Settings")
        }
        .foregroundStyle(.white)
    }

    private var scoreBlock: some View {
        VStack(spacing: 2) {
            Text(game.score.formatted())
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.snappy, value: game.score)
            Text("Level \(game.level) · Sudokus \(game.sudokus)")
                .textCase(.uppercase)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            Text("\(modeLabel) · Best \(game.bestScore)")
                .textCase(.uppercase)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.tertiary)
        }
        .foregroundStyle(.white)
    }

    @ViewBuilder private var bannerView: some View {
        if let b = game.banner {
            Text(b.text)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(b.perfect ? Palette.color(Palette.gold) : .white))
                .foregroundStyle(Palette.color(Palette.background))
                .padding(.top, 4)
                .id(b.id)
                .transition(.scale.combined(with: .opacity))
                .task(id: b.id) {
                    try? await Task.sleep(for: .seconds(1.2))
                    if !game.isFrozen { withAnimation { game.clearBanner(id: b.id) } }
                }
        }
    }

    private var gameOverOverlay: some View {
        VStack(spacing: 12) {
            Text("Game over").font(GameStyle.font(32, .black)).textCase(.uppercase).tracking(1.5)
            if isNewBest {
                Text("New best!")
                    .font(GameStyle.font(13, .black)).textCase(.uppercase).tracking(1)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(GameStyle.gold))
                    .foregroundStyle(GameStyle.ink)
            }
            scoreLine
            HStack(spacing: 8) {
                StatTile(value: game.regionsCleared.formatted(), label: "Clears")
                StatTile(value: game.sudokus.formatted(), label: "Sudokus")
                StatTile(value: "×\(game.maxCombo)", label: "Best combo")
            }
            if game.mode == .daily, stats.todayStreak > 0 {
                Label("Daily streak: \(stats.todayStreak)", systemImage: "flame.fill")
                    .font(GameStyle.font(15, .heavy))
                    .foregroundStyle(Palette.color(Palette.digits[2]))
            }
            VStack(spacing: 10) {
                Button { game.reset() } label: {
                    Label("Play again", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.game)
                HStack(spacing: 10) {
                    if let summary, let shareImage {
                        ShareLink(item: shareImage,
                                  message: Text(summary.shareText),
                                  preview: SharePreview(summary.title, image: shareImage)) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.game(.secondary, compact: true))
                    }
                    Button {
                        gameCenter.showLeaderboard(for: game.mode)
                    } label: {
                        Label("Leaderboard", systemImage: "trophy.fill")
                    }
                    .buttonStyle(.game(.secondary, compact: true))
                }
            }
            .padding(.top, 6)
        }
        .gameCard()
    }
}

struct PiecePreview: View {
    let title: LocalizedStringKey
    let piece: Piece?
    var large = false

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
            Canvas { ctx, size in
                guard let piece, !piece.blocks.isEmpty else { return }
                let xs = piece.blocks.map(\.dx), ys = piece.blocks.map(\.dy)
                let w = CGFloat(xs.max()! - xs.min()! + 1), h = CGFloat(ys.max()! - ys.min()! + 1)
                let cell = min(size.width / max(w, 2), size.height / max(h, 2)) * 0.95
                let ox = (size.width - w * cell) / 2, oy = (size.height - h * cell) / 2
                for b in piece.blocks {
                    let x = ox + CGFloat(b.dx - xs.min()!) * cell
                    let y = oy + CGFloat(ys.max()! - b.dy) * cell
                    let rect = CGRect(x: x + 1, y: y + 1, width: cell - 2, height: cell - 2)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: cell * 0.2), with: .color(Palette.color(Palette.digits[b.digit])))
                    ctx.draw(Text(verbatim: "\(b.digit)")
                                .font(.system(size: cell * 0.55, weight: .heavy, design: .rounded))
                                .foregroundStyle(Palette.color(Palette.ink)),
                             at: CGPoint(x: rect.midX, y: rect.midY))
                }
            }
            .frame(width: large ? 110 : 64, height: large ? 90 : 52)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 12).fill(Palette.color(Palette.panel)))
    }
}

struct ControlsBar: View {
    /// `all` is the single row under the board; `move` and `drop` are the two thumb pads of the wide layout.
    enum Group { case all, move, drop }
    let game: Game
    var group: Group = .all

    var body: some View {
        switch group {
        case .all:
            HStack(spacing: 10) {
                left; right; rotate; cycle; hold; soft; hard
            }
            .padding(.horizontal, 12)
        case .move:
            VStack(spacing: 10) {
                HStack(spacing: 10) { rotate; cycle }
                HStack(spacing: 10) { left; right }
            }
            .controlSize(.large)
        case .drop:
            VStack(spacing: 10) {
                HStack(spacing: 10) { hold; soft }
                hard
            }
            .controlSize(.large)
        }
    }

    private var left: some View { control("arrow.left", "Move left", repeats: true) { game.move(-1) } }
    private var right: some View { control("arrow.right", "Move right", repeats: true) { game.move(1) } }
    private var rotate: some View { control("arrow.clockwise", "Rotate") { game.rotate() } }
    private var cycle: some View { control("arrow.triangle.2.circlepath", "Cycle digits") { game.cycleDigits() } }
    private var hold: some View { control("tray.and.arrow.down", "Hold") { game.hold() } }
    private var soft: some View { control("arrow.down", "Soft drop", repeats: true) { game.softDrop() } }
    private var hard: some View { control("arrow.down.to.line", "Hard drop") { game.hardDrop() } }

    private func control(_ icon: String, _ label: LocalizedStringKey, repeats: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: group == .all ? 18 : 22, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: group == .all ? 48 : 64)
                .background(RoundedRectangle(cornerRadius: 12).fill(Palette.color(Palette.slotB)))
        }
        .buttonRepeatBehavior(repeats ? .enabled : .disabled)
        .foregroundStyle(.white)
        .accessibilityLabel(label)
    }
}
