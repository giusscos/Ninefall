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

            VStack(spacing: 10) {
                header
                HStack(alignment: .top) {
                    PiecePreview(title: "HOLD", piece: game.held)
                    Spacer()
                    scoreBlock
                    Spacer()
                    PiecePreview(title: "NEXT", piece: game.next.first)
                }
                .padding(.horizontal, 16)

                MetalBoardView(game: game)
                    .overlay(alignment: .top) { bannerView }

                ControlsBar(game: game)
            }
            .padding(.vertical, 8)

            if game.isGameOver && offerContinue {
                continueOverlay
            } else if game.isGameOver {
                gameOverOverlay
            } else if game.isPaused && !showSettings && !showTutorial {
                pauseOverlay
            }
        }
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
            .presentationDetents([.large])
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
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showPlus) {
            PlusView(store: store)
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
        guard game.mode == .daily else { return game.mode.rawValue.uppercased() }
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.timeZone = Game.utcCalendar.timeZone
        return "DAILY " + game.dailyDate.formatted(style).uppercased()
    }

    private var continueOverlay: some View {
        VStack(spacing: 14) {
            Text("KEEP GOING?").font(.system(size: 30, weight: .black, design: .rounded))
            Text("Score \(game.score)").font(.title3.bold()).monospacedDigit()
            Text("A Continue clears the top three rows.")
                .font(.footnote).foregroundStyle(.secondary)

            if store.isPlus {
                Button { useContinue() } label: {
                    Label("Continue · free with Plus", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Palette.color(Palette.digits[6]))
            } else if continues.count > 0 {
                Button { useContinue() } label: {
                    Label("Continue · \(continues.count) left", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Palette.color(Palette.digits[6]))
            } else {
                if let next = continues.wallet.nextRecharge() {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text("Next free Continue in \(Duration.seconds(max(0, next.timeIntervalSince(context.date))).formatted(.units(allowed: [.hours, .minutes], width: .narrow)))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if let pack = store.continuesPack {
                    Button {
                        Task {
                            await store.buy(pack)
                            if continues.count > 0 { useContinue() }
                        }
                    } label: {
                        Text("Get \(Store.continuesPerPack) Continues · \(pack.displayPrice)")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.color(Palette.digits[6]))
                    .disabled(store.state == .purchasing)
                }
                Button("Plus: a free Continue every game") { showPlus = true }
                    .font(.footnote.bold())
            }

            Button("End game") { finishGame() }
                .font(.subheadline.bold())
                .buttonStyle(.bordered)
                .tint(.white)
        }
        .font(.headline)
        .foregroundStyle(.white)
        .padding(28)
        .frame(maxWidth: 340)
        .background(RoundedRectangle(cornerRadius: 24).fill(.ultraThinMaterial))
    }

    private var pauseOverlay: some View {
        VStack(spacing: 14) {
            Text("PAUSED").font(.system(size: 34, weight: .black, design: .rounded))
            Text(modeLabel).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
            Button("Resume") { game.isPaused = false }
                .font(.headline)
                .buttonStyle(.borderedProminent)
                .tint(Palette.color(Palette.digits[6]))
        }
        .foregroundStyle(.white)
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 24).fill(.ultraThinMaterial))
    }

    private var header: some View {
        HStack {
            Text("NINEFALL")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .tracking(3)
            Spacer()
            Button {
                game.isPaused.toggle()
            } label: {
                Image(systemName: game.isPaused ? "play.fill" : "pause.fill").font(.title3)
            }
            .accessibilityLabel(game.isPaused ? "Resume" : "Pause")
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
        .padding(.horizontal, 16)
    }

    private var scoreBlock: some View {
        VStack(spacing: 2) {
            Text("\(game.score)")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.snappy, value: game.score)
            Text("LEVEL \(game.level) · SUDOKUS \(game.sudokus)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            Text("\(modeLabel) · BEST \(game.bestScore)")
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
        VStack(spacing: 14) {
            Text("GAME OVER").font(.system(size: 34, weight: .black, design: .rounded))
            if isNewBest {
                Text("NEW BEST!")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Palette.color(Palette.gold)))
                    .foregroundStyle(Palette.color(Palette.background))
            }
            Text("Score \(game.score)").font(.title3.bold()).monospacedDigit()
            Text("\(game.regionsCleared) regions · \(game.sudokus) sudokus · best combo ×\(game.maxCombo)")
                .font(.footnote).foregroundStyle(.secondary)
            if game.mode == .daily, stats.todayStreak > 0 {
                Text("🔥 \(stats.todayStreak)-day Daily streak").font(.subheadline.bold())
            }
            Button("Play again") { game.reset() }
                .font(.headline)
                .buttonStyle(.borderedProminent)
                .tint(Palette.color(Palette.digits[6]))
            HStack(spacing: 12) {
                if let summary, let shareImage {
                    ShareLink(item: shareImage,
                              message: Text(summary.shareText),
                              preview: SharePreview(summary.title, image: shareImage)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
                Button {
                    gameCenter.showLeaderboard(for: game.mode)
                } label: {
                    Label("Leaderboard", systemImage: "trophy")
                }
            }
            .font(.subheadline.bold())
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .foregroundStyle(.white)
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 24).fill(.ultraThinMaterial))
    }
}

struct PiecePreview: View {
    let title: String
    let piece: Piece?

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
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
                    ctx.draw(Text("\(b.digit)")
                                .font(.system(size: cell * 0.55, weight: .heavy, design: .rounded))
                                .foregroundStyle(Palette.color(Palette.ink)),
                             at: CGPoint(x: rect.midX, y: rect.midY))
                }
            }
            .frame(width: 64, height: 52)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 12).fill(Palette.color(Palette.panel)))
    }
}

struct ControlsBar: View {
    let game: Game

    var body: some View {
        HStack(spacing: 10) {
            control("arrow.left", "Move left", repeats: true) { game.move(-1) }
            control("arrow.right", "Move right", repeats: true) { game.move(1) }
            control("arrow.clockwise", "Rotate") { game.rotate() }
            control("arrow.triangle.2.circlepath", "Cycle digits") { game.cycleDigits() }
            control("tray.and.arrow.down", "Hold") { game.hold() }
            control("arrow.down", "Soft drop", repeats: true) { game.softDrop() }
            control("arrow.down.to.line", "Hard drop") { game.hardDrop() }
        }
        .padding(.horizontal, 12)
    }

    private func control(_ icon: String, _ label: String, repeats: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(RoundedRectangle(cornerRadius: 12).fill(Palette.color(Palette.slotB)))
        }
        .buttonRepeatBehavior(repeats ? .enabled : .disabled)
        .foregroundStyle(.white)
        .accessibilityLabel(label)
    }
}

struct SettingsView: View {
    @Bindable var game: Game
    @Bindable var feedback: Feedback
    let store: Store
    @Binding var themeRaw: String
    var showTutorial: () -> Void
    var playDaily: (Date?) -> Void
    @State private var showPlus = false
    @State private var showArchive = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { showPlus = true } label: {
                        HStack {
                            Label(store.isPlus ? "Ninefall Plus" : "Get Ninefall Plus", systemImage: "sparkles")
                            Spacer()
                            if store.isPlus {
                                Image(systemName: "checkmark.seal.fill").foregroundStyle(Palette.color(Palette.digits[4]))
                            } else {
                                Text(store.plus?.displayPrice ?? "").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section {
                    Picker("Mode", selection: Binding(get: { game.mode }, set: { game.setMode($0) })) {
                        ForEach(GameMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Text(game.mode.blurb)
                        .font(.footnote).foregroundStyle(.secondary)
                } header: {
                    Text("Mode")
                    Button("Daily archive") { showArchive = true }
                } footer: {
                    Text("Switching mode starts a new game.")
                }
                Section {
                    Picker("Board theme", selection: $themeRaw) {
                        ForEach(Palette.Theme.allCases) { t in
                            Text(t.needsPlus && !store.isPlus ? "\(t.rawValue) 🔒" : t.rawValue).tag(t.rawValue)
                        }
                    }
                } header: {
                    Text("Look")
                } footer: {
                    if !store.isPlus { Text("Forest, Plum and Graphite come with Plus.") }
                }
                Section("Feel") {
                    Toggle("Sound", isOn: $feedback.soundOn)
                    Toggle("Haptics", isOn: $feedback.hapticsOn)
                    Toggle("Highlight repeated digits", isOn: $game.showConflicts)
                }
                Section("Help") {
                    Button("How to play", action: showTutorial)
                    Text("Drag sideways to move · tap to rotate · swipe up to cycle digits · drag down to soft drop · flick down to hard drop")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Button("Restore Purchases") { Task { await store.restore() } }
                    Button("Restart", role: .destructive) { game.reset(); game.isPaused = true }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPlus) { PlusView(store: store) }
            .sheet(isPresented: $showArchive) {
                DailyArchiveView(isPlus: store.isPlus,
                                 onPlay: { date in
                                     showArchive = false
                                     playDaily(date)
                                 },
                                 onGetPlus: {
                                     showArchive = false
                                     // Let the archive sheet finish closing before opening Plus.
                                     DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showPlus = true }
                                 })
            }
        }
    }
}
