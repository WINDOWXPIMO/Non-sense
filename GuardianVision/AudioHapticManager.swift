import Foundation
import AVFoundation
import UIKit
import WatchConnectivity
import Combine

struct AlertRequest {
    let priority: Int
    let cue: String
    let label: String
    let pan: Float
    let freq: Double
    let proximity: Float // 0.0 (멀리) ~ 1.0 (코앞)
}

final class AudioHapticManager: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = AudioHapticManager()

    @Published var watchReachable = false
    @Published var activeAlertsText: [String] = []

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let synthesizer = AVSpeechSynthesizer()
    private let audioFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44100, channels: 2, interleaved: false)!

    private var lastBeepTime: Date = .distantPast
    private var lastSpeechTime: Date = .distantPast
    private var lastWatchTime: Date = .distantPast

    override init() {
        super.init()
        setupAudio()
        setupWatch()
    }

    private func setupAudio() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("AudioSession error: \(error)")
        }
        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: audioFormat)
        try? engine.start()
    }

    private func setupWatch() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func previewFrequency(_ freq: Double, pan: Float = 0) {
        playSpatialBeep(duration: 0.16, pan: pan, freq: freq)
    }

    func processAlerts(_ candidates: [AlertRequest], speak: Bool) {
        let top3 = Array(candidates.sorted {
            if $0.priority != $1.priority { return $0.priority < $1.priority }
            return $0.proximity > $1.proximity
        }.prefix(3))

        DispatchQueue.main.async {
            self.activeAlertsText = top3.map { "[\($0.priority)순위] \($0.label)" }
        }
        guard let primary = top3.first else { return }

        let now = Date()
        let p = Double(max(0.0, min(1.0, primary.proximity)))
        let beepInterval = max(0.14, 1.05 - p * 0.91) // 멀면 1.05초, 코앞이면 0.14초
        let customFreq = HearingProfileManager.shared.frequency(for: primary.priority, fallback: primary.freq)

        if now.timeIntervalSince(lastBeepTime) >= beepInterval {
            lastBeepTime = now
            let beepDur = p > 0.65 ? 0.08 : 0.13
            playSpatialBeep(duration: beepDur, pan: primary.pan, freq: customFreq)
            triggerPhoneHaptic(cue: primary.cue)
        }

        let watchInterval = max(0.42, beepInterval)
        if now.timeIntervalSince(lastWatchTime) >= watchInterval {
            lastWatchTime = now
            let isDanger = (primary.priority == 1 || primary.cue == "stop")
            sendToWatch(cue: primary.cue, label: primary.label, isDanger: isDanger)
        }

        if speak, !synthesizer.isSpeaking, now.timeIntervalSince(lastSpeechTime) >= 2.5 {
            lastSpeechTime = now
            let utter = AVSpeechUtterance(string: primary.label)
            let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ko-KR" }
            let selected = voices.first(where: { ($0.name.contains("Siri") || $0.identifier.lowercased().contains("siri")) && ($0.name.contains("2") || $0.gender == .female) })
                ?? voices.first(where: { $0.name.contains("Siri") || $0.identifier.lowercased().contains("siri") })
                ?? voices.first(where: { $0.quality == .premium })
                ?? voices.first(where: { $0.quality == .enhanced })
                ?? AVSpeechSynthesisVoice(language: "ko-KR")
            utter.voice = selected
            utter.rate = 0.53
            synthesizer.speak(utter)
        }
    }

    private func playSpatialBeep(duration: Double, pan: Float, freq: Double) {
        let sampleRate = audioFormat.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount

        let boosted = max(-1.0, min(1.0, pan * 1.8))
        let leftGain: Float
        let rightGain: Float
        if boosted >= 0.15 {
            rightGain = 1.0
            leftGain = max(0.06, 1.0 - boosted)
        } else if boosted <= -0.15 {
            leftGain = 1.0
            rightGain = max(0.06, 1.0 + boosted)
        } else {
            leftGain = 1.0
            rightGain = 1.0
        }

        if let channels = buffer.floatChannelData {
            for i in 0..<Int(frameCount) {
                let t = Double(i) / sampleRate
                let env = Float(sin(.pi * Double(i) / Double(frameCount)))
                let sample = Float(sin(2.0 * .pi * freq * t)) * 0.35 * env
                channels[0][i] = sample * leftGain
                channels[1][i] = sample * rightGain
            }
        }

        if !engine.isRunning { try? engine.start() }
        playerNode.pan = 0
        playerNode.stop()
        playerNode.scheduleBuffer(buffer, at: nil, options: [])
        playerNode.play()
    }

    private func triggerPhoneHaptic(cue: String) {
        DispatchQueue.main.async {
            switch cue {
            case "stop":
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            case "go":
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            default:
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        }
    }

    private func sendToWatch(cue: String, label: String, isDanger: Bool) {
        guard WCSession.default.activationState == .activated, WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["cue": cue, "label": label, "isDanger": isDanger], replyHandler: nil, errorHandler: nil)
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { self.watchReachable = session.isReachable }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.watchReachable = session.isReachable }
    }
}
