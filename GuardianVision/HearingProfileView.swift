import SwiftUI
import UIKit

struct HearingProfileView: View {
    @ObservedObject var manager = HearingProfileManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("현재 상태") {
                    Text(manager.statusText)
                        .font(.subheadline.bold())
                }

                Section {
                    Button("🎧 Apple 건강 앱(AirPods Pro) 불러오기") {
                        manager.fetchFromHealthKit()
                    }
                    Button("⚙️ AirPods 청력 테스트 하러 가기") {
                        openAirPodsHearingSettings()
                    }
                    Button("🧪 샘플 난청 데이터로 체험하기") {
                        manager.loadSampleHighFreqLoss()
                    }
                } header: {
                    Text("청력검사 데이터 불러오기")
                } footer: {
                    Text("AirPods 착용 후 설정 상단 'AirPods Pro' > 청력 건강 > 청력 테스트 받기에서 검사한 뒤 불러올 수 있어요.")
                }

                if !manager.points.isEmpty {
                    Section("주파수별 청력 역치 (낮을수록 잘 들림)") {
                        ForEach(manager.points) { pt in
                            HStack {
                                Text("\(Int(pt.freqHz)) Hz")
                                    .bold()
                                Spacer()
                                Text("좌 \(pt.leftDb.map { "\(Int($0))dB" } ?? "-") · 우 \(pt.rightDb.map { "\(Int($0))dB" } ?? "-")")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                Section("추천 경고음 주파수 (직접 들어보고 확인)") {
                    toneRow(title: "1순위 위험 (빨간불·차량·횡단보도)", freq: manager.freq1, pan: 0)
                    toneRow(title: "2순위 사람 (전방·측면)", freq: manager.freq2, pan: -0.7)
                    toneRow(title: "3순위 보조 (초록불·점자블록)", freq: manager.freq3, pan: 0.7)
                }

                Section {
                    Button("✅ 이 프로필로 저장 및 적용") {
                        manager.saveAndApply(sourceLabel: "맞춤 주파수(\(Int(manager.freq1))/\(Int(manager.freq2))/\(Int(manager.freq3))Hz) 적용 중")
                        dismiss()
                    }
                    .bold()

                    Button("기본 주파수로 초기화", role: .destructive) {
                        manager.resetToDefault()
                    }
                }
            }
            .navigationTitle("청력 맞춤 설정")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    private func openAirPodsHearingSettings() {
        if let btURL = URL(string: "App-Prefs:root=Bluetooth"),
           UIApplication.shared.canOpenURL(btURL) {
            UIApplication.shared.open(btURL)
        } else if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settingsURL)
        }
    }

    private func toneRow(title: String, freq: Double, pan: Float) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundColor(.secondary)
                Text("\(Int(freq)) Hz").font(.headline)
            }
            Spacer()
            Button("▶ 듣기") {
                AudioHapticManager.shared.previewFrequency(freq, pan: pan)
            }
            .buttonStyle(.bordered)
        }
    }
}
