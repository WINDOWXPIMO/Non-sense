import Foundation
import WatchKit
import WatchConnectivity
import HealthKit
import Combine

final class WatchHapticManager: NSObject, ObservableObject, WCSessionDelegate, HKWorkoutSessionDelegate {
    static let shared = WatchHapticManager()

    @Published var lastLabel = "대기 중"
    @Published var lastCue = "idle"
    @Published var isDanger = false
    @Published var isWalkingActive = false

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func toggleWalkingMode() {
        if isWalkingActive {
            stopWalkingSession()
        } else {
            startWalkingSession()
        }
    }

    func startWalkingSession() {
        let typesToShare: Set = [HKObjectType.workoutType()]
        healthStore.requestAuthorization(toShare: typesToShare, read: []) { [weak self] success, _ in
            guard let self else { return }
            if !success {
                DispatchQueue.main.async { self.lastLabel = "건강 권한 필요" }
                return
            }
            let config = HKWorkoutConfiguration()
            config.activityType = .walking
            config.locationType = .outdoor
            do {
                let session = try HKWorkoutSession(healthStore: self.healthStore, configuration: config)
                session.delegate = self
                session.startActivity(with: Date())
                self.workoutSession = session
                DispatchQueue.main.async {
                    self.isWalkingActive = true
                    self.isDanger = false
                    self.lastLabel = "보행 감시 중"
                }
            } catch {
                DispatchQueue.main.async { self.lastLabel = "세션 오류" }
            }
        }
    }

    func stopWalkingSession() {
        workoutSession?.end()
        workoutSession = nil
        DispatchQueue.main.async {
            self.isWalkingActive = false
            self.isDanger = false
            self.lastLabel = "대기 중"
        }
    }

    func play(cue: String, label: String, isDanger: Bool) {
        DispatchQueue.main.async {
            self.lastCue = cue
            self.lastLabel = label
            self.isDanger = isDanger
        }

        if isDanger {
            WKInterfaceDevice.current().play(.notification)
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        let cue = message["cue"] as? String ?? "idle"
        let label = message["label"] as? String ?? cue
        let danger = message["isDanger"] as? Bool ?? (cue == "stop")
        Task { @MainActor in self.play(cue: cue, label: label, isDanger: danger) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}
}
