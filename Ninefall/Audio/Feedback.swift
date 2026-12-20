import AVFoundation
import Observation
import UIKit

/// Turns game events into sound and haptics. Both can be switched off; choices are saved.
@Observable
final class Feedback {
    var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "soundOn") } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: "hapticsOn") } }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let synth = Synth()
    @ObservationIgnored private let tap = UIImpactFeedbackGenerator(style: .light)
    @ObservationIgnored private let thud = UIImpactFeedbackGenerator(style: .medium)
    @ObservationIgnored private let notify = UINotificationFeedbackGenerator()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        soundOn = defaults.object(forKey: "soundOn") as? Bool ?? true
        hapticsOn = defaults.object(forKey: "hapticsOn") as? Bool ?? true
    }

    func handle(_ e: GameEvent) {
        if soundOn { synth.play(Self.sound(for: e)) }
        guard hapticsOn else { return }
        switch e {
        case .lock: tap.impactOccurred()
        case .clear(_, let sudokus, _): sudokus > 0 ? notify.notificationOccurred(.success) : thud.impactOccurred()
        case .gameOver: notify.notificationOccurred(.error)
        case .levelUp: notify.notificationOccurred(.success)
        default: break
        }
    }

    static func sound(for e: GameEvent) -> Synth.Sound {
        switch e {
        case .move: .move
        case .rotate: .rotate
        case .cycle: .cycle
        case .hold: .hold
        case .softDrop: .softDrop
        case .lock: .lock
        case .clear(_, let sudokus, let combo): sudokus > 0 ? .sudoku(combo: combo) : .clear(combo: combo)
        case .levelUp, .continued: .levelUp
        case .gameOver: .gameOver
        }
    }
}

/// Procedural sound effects: short tones rendered once into PCM buffers, played through a small
/// voice pool. No audio files needed. Uses the ambient session, so it respects the silent switch
/// and mixes with the player's music.
final class Synth {
    enum Sound: Hashable {
        case move, rotate, cycle, hold, softDrop, lock, levelUp, gameOver
        case clear(combo: Int), sudoku(combo: Int)
    }

    private struct Note { var freq: Double; var start: Double; var dur: Double; var gain: Double = 1 }
    private enum Wave { case sine, triangle, soft }

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var voices: [AVAudioPlayerNode] = []
    private var nextVoice = 0
    private var cache: [Sound: AVAudioPCMBuffer] = [:]

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<8 {
            let v = AVAudioPlayerNode()
            engine.attach(v)
            engine.connect(v, to: engine.mainMixerNode, format: format)
            voices.append(v)
        }
        engine.mainMixerNode.outputVolume = 0.8
    }

    func play(_ sound: Sound) {
        guard ensureRunning(), let buffer = buffer(for: sound) else { return }
        let v = voices[nextVoice]
        nextVoice = (nextVoice + 1) % voices.count
        v.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !v.isPlaying { v.play() }
    }

    private func ensureRunning() -> Bool {
        if engine.isRunning { return true }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            for v in voices { v.play() }
            return true
        } catch {
            return false
        }
    }

    private func buffer(for s: Sound) -> AVAudioPCMBuffer? {
        if let b = cache[s] { return b }
        let b = render(s)
        cache[s] = b
        return b
    }

    // MARK: Sound design

    private static func semis(_ n: Int) -> Double { pow(2, Double(n) / 12) }

    private func render(_ s: Sound) -> AVAudioPCMBuffer? {
        switch s {
        case .move:
            return tone([Note(freq: 1046, start: 0, dur: 0.025)], wave: .triangle, volume: 0.10)
        case .softDrop:
            return tone([Note(freq: 784, start: 0, dur: 0.02)], wave: .triangle, volume: 0.07)
        case .rotate:
            return tone([Note(freq: 1318, start: 0, dur: 0.035)], wave: .triangle, volume: 0.12)
        case .cycle:
            return tone([Note(freq: 988, start: 0, dur: 0.03), Note(freq: 1318, start: 0.03, dur: 0.04)],
                        wave: .triangle, volume: 0.12)
        case .hold:
            return tone([Note(freq: 659, start: 0, dur: 0.05), Note(freq: 494, start: 0.05, dur: 0.06)],
                        wave: .sine, volume: 0.18)
        case .lock:
            return tone([Note(freq: 196, start: 0, dur: 0.08), Note(freq: 98, start: 0, dur: 0.08, gain: 0.6)],
                        wave: .soft, volume: 0.32)
        case .clear(let combo):
            let k = Self.semis(min(combo - 1, 7) * 2)
            let notes = [523.25, 659.25, 783.99].enumerated().map {
                Note(freq: $0.element * k, start: Double($0.offset) * 0.055, dur: 0.16)
            }
            return tone(notes, wave: .triangle, volume: 0.2)
        case .sudoku(let combo):
            let k = Self.semis(min(combo - 1, 7) * 2)
            var notes = [523.25, 659.25, 783.99, 1046.5, 1318.5].enumerated().map {
                Note(freq: $0.element * k, start: Double($0.offset) * 0.06, dur: 0.22)
            }
            notes.append(Note(freq: 1046.5 * k, start: 0.3, dur: 0.5, gain: 0.7))
            notes.append(Note(freq: 1568 * k, start: 0.3, dur: 0.5, gain: 0.5))
            return tone(notes, wave: .sine, volume: 0.24)
        case .levelUp:
            return tone([Note(freq: 784, start: 0, dur: 0.1), Note(freq: 1046.5, start: 0.09, dur: 0.25)],
                        wave: .sine, volume: 0.22)
        case .gameOver:
            let notes = [392.0, 329.6, 261.6, 196.0].enumerated().map {
                Note(freq: $0.element, start: Double($0.offset) * 0.16, dur: 0.3)
            }
            return tone(notes, wave: .soft, volume: 0.26)
        }
    }

    private func tone(_ notes: [Note], wave: Wave, volume: Double) -> AVAudioPCMBuffer? {
        let sr = format.sampleRate
        let length = (notes.map { $0.start + $0.dur }.max() ?? 0) + 0.02
        let frames = AVAudioFrameCount(length * sr)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let out = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        for i in 0..<Int(frames) { out[i] = 0 }

        for n in notes {
            let s0 = Int(n.start * sr), count = Int(n.dur * sr)
            let attack = min(0.004 * sr, Double(count) * 0.2)
            for j in 0..<count where s0 + j < Int(frames) {
                let t = Double(j) / sr
                let phase = 2 * Double.pi * n.freq * t
                let v: Double
                switch wave {
                case .sine: v = sin(phase)
                case .triangle: v = 2 / .pi * asin(sin(phase))
                case .soft: v = sin(phase) * 0.8 + sin(phase * 2) * 0.2
                }
                // Short attack, exponential decay: plucky and click-free.
                let env = min(1, Double(j) / attack) * exp(-4.5 * Double(j) / Double(count))
                out[s0 + j] += Float(v * env * n.gain * volume)
            }
        }
        return buf
    }
}
