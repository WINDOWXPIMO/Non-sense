import SwiftUI
import AVFoundation
import UIKit

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }
    func updateUIView(_ uiView: PreviewUIView, context: Context) {}

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

private enum BrandTheme {
    static let bg = Color(red: 11 / 255, green: 16 / 255, blue: 27 / 255)
    static let surface = Color(red: 21 / 255, green: 30 / 255, blue: 48 / 255)
    static let yellow = Color(red: 255 / 255, green: 214 / 255, blue: 10 / 255)
    static let sky = Color(red: 56 / 255, green: 189 / 255, blue: 248 / 255)

    static func hapticConfirm() {
        let gen = UIImpactFeedbackGenerator(style: .heavy)
        gen.impactOccurred()
    }
}

private final class UISpeechHelper {
    static let shared = UISpeechHelper()
    private let synth = AVSpeechSynthesizer()

    func say(_ text: String) {
        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "ko-KR" }
        let selected = voices.first(where: { ($0.name.contains("Siri") || $0.identifier.lowercased().contains("siri")) && ($0.name.contains("2") || $0.gender == .female) })
            ?? voices.first(where: { $0.name.contains("Siri") || $0.identifier.lowercased().contains("siri") })
            ?? voices.first(where: { $0.quality == .premium })
            ?? voices.first(where: { $0.quality == .enhanced })
            ?? AVSpeechSynthesisVoice(language: "ko-KR")
        utterance.voice = selected
        utterance.rate = 0.51
        synth.speak(utterance)
    }
}

struct ContentView: View {
    @StateObject private var audio = AudioHapticManager.shared
    @State private var isWalking = false
    @State private var selectedMode: UserProfileMode = .visual
    @State private var showHearingSheet = false

    var body: some View {
        Group {
            if isWalking {
                WalkingSessionView(
                    initialMode: selectedMode,
                    onStop: {
                        BrandTheme.hapticConfirm()
                        UISpeechHelper.shared.say("보행 안내를 종료하고 홈 화면으로 돌아갑니다.")
                        isWalking = false
                    },
                    onOpenHearing: {
                        UISpeechHelper.shared.say("청력 맞춤 설정을 엽니다.")
                        showHearingSheet = true
                    }
                )
            } else {
                HomeScreenView(
                    selectedMode: $selectedMode,
                    watchReachable: audio.watchReachable,
                    onStart: {
                        BrandTheme.hapticConfirm()
                        UISpeechHelper.shared.say("보행 안내를 시작합니다.")
                        isWalking = true
                    },
                    onOpenHearing: {
                        UISpeechHelper.shared.say("청력 맞춤 설정을 엽니다.")
                        showHearingSheet = true
                    }
                )
            }
        }
        .sheet(isPresented: $showHearingSheet) {
            HearingProfileView()
        }
    }
}

private struct HomeScreenView: View {
    @Binding var selectedMode: UserProfileMode
    let watchReachable: Bool
    let onStart: () -> Void
    let onOpenHearing: () -> Void

    @State private var showHoldHint = false

    var body: some View {
        VStack(spacing: 18) {
            // 1. 상단 바: 앱 이름 + 워치 상태 + 청력 설정
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Non-sense")
                        .font(.title2.bold())
                        .foregroundColor(.white)
                    Text(watchReachable ? "⌚️ 워치 진동 연결됨" : "📱 아이폰 진동 대기")
                        .font(.subheadline.bold())
                        .foregroundColor(BrandTheme.sky)
                }

                Spacer()

                Button(action: onOpenHearing) {
                    Label("청력 설정", systemImage: "ear.badge.waveform")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(BrandTheme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(BrandTheme.sky.opacity(0.6), lineWidth: 1.5)
                        )
                        .cornerRadius(14)
                }
            }
            .padding(.top, 12)

            // 2. 좌·우 2분할 모드 선택 카드
            VStack(alignment: .leading, spacing: 8) {
                Text("안내 방식 (좌·우 선택)")
                    .font(.subheadline.bold())
                    .foregroundColor(.white.opacity(0.8))

                HStack(spacing: 12) {
                    ForEach(UserProfileMode.allCases, id: \.self) { mode in
                        let isSelected = selectedMode == mode
                        Button(action: {
                            selectedMode = mode
                            let line = mode == .visual
                                ? "시각장애인용, 음성과 진동 모드입니다."
                                : "시청각장애인용, 주파수와 진동 모드입니다."
                            UISpeechHelper.shared.say(line)
                        }) {
                            VStack(spacing: 10) {
                                Image(systemName: mode == .visual ? "speaker.wave.2.fill" : "waveform.path.ecg")
                                    .font(.title.bold())
                                Text(mode == .visual ? "시각장애인용" : "시청각장애인용")
                                    .font(.headline.bold())
                                Text(mode == .visual ? "음성 + 진동" : "주파수 + 진동")
                                    .font(.caption.bold())
                                    .opacity(0.85)
                            }
                            .foregroundColor(isSelected ? BrandTheme.bg : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 22)
                            .background(isSelected ? BrandTheme.sky : BrandTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(isSelected ? BrandTheme.sky : Color.white.opacity(0.15), lineWidth: 2)
                            )
                            .cornerRadius(18)
                        }
                    }
                }
            }

            // 3. 메인 초대형 시작 버튼 (1초 이상 길게 누르기)
            VStack(spacing: 14) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 54, weight: .bold))
                Text("보행 안내 시작")
                    .font(.largeTitle.bold())
                Text("1초간 길게 눌러 시작")
                    .font(.headline.bold())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(BrandTheme.bg.opacity(0.14))
                    .cornerRadius(10)

                if showHoldHint {
                    Text("실수 방지를 위해 1초 이상 꾹 눌러 주세요")
                        .font(.subheadline.bold())
                        .foregroundColor(.red)
                }
            }
            .foregroundColor(BrandTheme.bg)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BrandTheme.yellow)
            .cornerRadius(28)
            .contentShape(Rectangle())
            .onTapGesture {
                showHoldHint = true
                UISpeechHelper.shared.say("보행 안내 시작 버튼입니다. 시작하려면 1초간 길게 눌러 주세요.")
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    showHoldHint = false
                }
            }
            .onLongPressGesture(minimumDuration: 1.0) {
                onStart()
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .background(BrandTheme.bg.ignoresSafeArea())
        .onAppear {
            UISpeechHelper.shared.say("넌센스입니다. 왼쪽은 시각장애인용, 오른쪽은 시청각장애인용이며, 아래 노란 버튼을 1초간 길게 누르면 보행 안내를 시작합니다.")
        }
    }
}

private struct WalkingSessionView: View {
    let initialMode: UserProfileMode
    let onStop: () -> Void
    let onOpenHearing: () -> Void

    @StateObject private var vision = VisionManager()
    @StateObject private var audio = AudioHapticManager.shared
    @State private var showTopHint = false

    func boxColor(for category: String) -> Color {
        switch category {
        case "danger": return .red
        case "person_near": return .orange
        case "person_far": return .cyan
        case "crosswalk": return .green
        case "paving": return .yellow
        default: return .white.opacity(0.65)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 1. 카메라 프리뷰 + 인식 박스
                CameraPreviewView(session: vision.session)
                    .ignoresSafeArea()

                ForEach(vision.detections) { det in
                    let box = CGRect(
                        x: det.rect.minX * geo.size.width,
                        y: det.rect.minY * geo.size.height,
                        width: det.rect.width * geo.size.width,
                        height: det.rect.height * geo.size.height
                    )
                    let color = boxColor(for: det.category)
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                            .stroke(color, lineWidth: 2.5)
                            .frame(width: box.width, height: box.height)
                        Text("\(det.label) \(Int(det.confidence * 100))%")
                            .font(.caption2.bold())
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(color.opacity(0.85))
                            .foregroundColor(.black)
                    }
                    .position(x: box.midX, y: box.midY)
                }

                // 2. 상단 1/3 (종료 존) + 중앙 1/3 (뷰 전용) + 하단 1/3 (모드 전환 존)
                VStack(spacing: 0) {
                    // 상단 1/3 투명 터치 영역 = 1초 길게 눌러 종료
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.red.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(Color.red.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                showTopHint = true
                                UISpeechHelper.shared.say("종료하려면 화면 위쪽을 1초간 길게 눌러 주세요.")
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    showTopHint = false
                                }
                            }
                            .onLongPressGesture(minimumDuration: 1.0) {
                                onStop()
                            }

                        VStack(spacing: 6) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(vision.statusBanner)
                                        .font(.subheadline.bold())
                                    Spacer()
                                    Button("🎧 청력") { onOpenHearing() }
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(BrandTheme.sky)
                                        .foregroundColor(BrandTheme.bg)
                                        .cornerRadius(8)
                                    Text(audio.watchReachable ? "⌚️ 연결됨" : "📱 폰 진동")
                                        .font(.caption.bold())
                                }
                                .foregroundColor(.white)

                                if audio.activeAlertsText.isEmpty {
                                    Text("알림 대기 중 (근접·위험 시 최대 3개만 알림)")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.75))
                                } else {
                                    ForEach(audio.activeAlertsText, id: \.self) { line in
                                        Text(line)
                                            .font(.caption.bold())
                                            .foregroundColor(BrandTheme.yellow)
                                    }
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(BrandTheme.bg.opacity(0.85))
                            .cornerRadius(14)

                            Text(showTopHint ? "1초 이상 꾹 누르면 종료됩니다" : "▲ 상단 영역 1초 꾹 눌러 종료")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Color.red.opacity(0.75))
                                .cornerRadius(10)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                    }
                    .frame(height: geo.size.height / 3)

                    Spacer()

                    // 하단 1/3 투명 터치 영역 = 1초 길게 눌러 모드 전환
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(BrandTheme.sky.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(BrandTheme.sky.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                let cur = vision.userMode == .visual ? "시각장애인용" : "시청각장애인용"
                                UISpeechHelper.shared.say("현재 \(cur) 모드입니다. 바꾸려면 아래쪽을 1초간 길게 누르세요.")
                            }
                            .onLongPressGesture(minimumDuration: 1.0) {
                                BrandTheme.hapticConfirm()
                                let next: UserProfileMode = vision.userMode == .visual ? .deafBlind : .visual
                                vision.userMode = next
                                let line = next == .visual
                                    ? "시각장애인용 모드로 바꿨습니다."
                                    : "시청각장애인용 모드로 바꿨습니다."
                                UISpeechHelper.shared.say(line)
                            }

                        VStack(spacing: 6) {
                            Text("▼ 하단 영역 1초 꾹 눌러 모드 전환")
                                .font(.caption.bold())
                                .foregroundColor(BrandTheme.bg)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(BrandTheme.sky.opacity(0.9))
                                .cornerRadius(10)

                            Text("현재: \(vision.userMode.rawValue)")
                                .font(.headline.bold())
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(BrandTheme.bg.opacity(0.85))
                                .cornerRadius(14)
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                    }
                    .frame(height: geo.size.height / 3)
                }
            }
        }
        .onAppear {
            vision.userMode = initialMode
        }
        .onDisappear {
            DispatchQueue.global(qos: .userInitiated).async {
                if vision.session.isRunning {
                    vision.session.stopRunning()
                }
            }
        }
    }
}
