import Foundation
import HealthKit
import Combine

struct AudiogramPoint: Identifiable {
    let id = UUID()
    let freqHz: Double
    let leftDb: Double?
    let rightDb: Double?

    var avgDb: Double {
        let vals = [leftDb, rightDb].compactMap { $0 }
        guard !vals.isEmpty else { return 999 }
        return vals.reduce(0, +) / Double(vals.count)
    }
}

final class HearingProfileManager: ObservableObject {
    static let shared = HearingProfileManager()

    @Published var points: [AudiogramPoint] = []
    @Published var freq1: Double = 880  // 1순위 위험
    @Published var freq2: Double = 620  // 2순위 사람
    @Published var freq3: Double = 520  // 3순위 보조
    @Published var hasCustomProfile: Bool = false
    @Published var statusText: String = "기본 주파수 사용 중"

    private let healthStore = HKHealthStore()
    private let defaults = UserDefaults.standard

    private init() {
        loadSaved()
    }

    func loadSaved() {
        hasCustomProfile = defaults.bool(forKey: "gv_hasCustomProfile")
        if hasCustomProfile {
            freq1 = defaults.double(forKey: "gv_freq1")
            freq2 = defaults.double(forKey: "gv_freq2")
            freq3 = defaults.double(forKey: "gv_freq3")
            statusText = defaults.string(forKey: "gv_source") ?? "저장된 맞춤 프로필 적용 중"
        }
    }

    func frequency(for priority: Int, fallback: Double) -> Double {
        guard hasCustomProfile else { return fallback }
        switch priority {
        case 1: return freq1
        case 2: return freq2
        default: return freq3
        }
    }

    func saveAndApply(sourceLabel: String) {
        defaults.set(true, forKey: "gv_hasCustomProfile")
        defaults.set(freq1, forKey: "gv_freq1")
        defaults.set(freq2, forKey: "gv_freq2")
        defaults.set(freq3, forKey: "gv_freq3")
        defaults.set(sourceLabel, forKey: "gv_source")
        hasCustomProfile = true
        statusText = sourceLabel
    }

    func resetToDefault() {
        defaults.set(false, forKey: "gv_hasCustomProfile")
        hasCustomProfile = false
        freq1 = 880; freq2 = 620; freq3 = 520
        statusText = "기본 주파수 사용 중"
    }

    func fetchFromHealthKit() {
        guard HKHealthStore.isHealthDataAvailable() else {
            DispatchQueue.main.async { self.statusText = "이 기기에서 건강 데이터를 쓸 수 없어요" }
            return
        }
        let audioType = HKObjectType.audiogramSampleType()
        healthStore.requestAuthorization(toShare: [], read: [audioType]) { [weak self] success, _ in
            guard let self else { return }
            if !success {
                DispatchQueue.main.async { self.statusText = "건강 앱 청력검사 읽기 권한이 필요해요" }
                return
            }
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let query = HKSampleQuery(sampleType: audioType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                guard let sample = samples?.first as? HKAudiogramSample else {
                    DispatchQueue.main.async {
                        self.statusText = "건강 앱에 청력검사 기록이 아직 없어요 (아래 샘플 체험 가능)"
                    }
                    return
                }
                let parsed = sample.sensitivityPoints.map { pt in
                    AudiogramPoint(
                        freqHz: pt.frequency.doubleValue(for: .hertz()),
                        leftDb: pt.leftEarSensitivity?.doubleValue(for: .decibelHearingLevel()),
                        rightDb: pt.rightEarSensitivity?.doubleValue(for: .decibelHearingLevel())
                    )
                }.sorted { $0.freqHz < $1.freqHz }

                DispatchQueue.main.async {
                    self.points = parsed
                    self.recommendFrom(points: parsed)
                    self.statusText = "AirPods Pro 청력검사 불러오기 완료"
                }
            }
            self.healthStore.execute(query)
        }
    }

    func loadSampleHighFreqLoss() {
        let sample: [AudiogramPoint] = [
            AudiogramPoint(freqHz: 250, leftDb: 15, rightDb: 18),
            AudiogramPoint(freqHz: 500, leftDb: 20, rightDb: 22),
            AudiogramPoint(freqHz: 1000, leftDb: 28, rightDb: 30),
            AudiogramPoint(freqHz: 2000, leftDb: 48, rightDb: 52),
            AudiogramPoint(freqHz: 4000, leftDb: 68, rightDb: 72),
            AudiogramPoint(freqHz: 8000, leftDb: 78, rightDb: 80)
        ]
        self.points = sample
        recommendFrom(points: sample)
        statusText = "샘플 고주파 난청 프로필 분석 완료"
    }

    private func recommendFrom(points: [AudiogramPoint]) {
        let best3 = points.sorted { $0.avgDb < $1.avgDb }.prefix(3).map { $0.freqHz }.sorted(by: >)
        if best3.count == 3 {
            freq1 = best3[0] // 가장 잘 들리는 대역 중 높은 음 = 1순위 위험
            freq2 = best3[1] // 중간 = 2순위 사람
            freq3 = best3[2] // 낮은 음 = 3순위 보조
        }
    }
}
