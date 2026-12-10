import SwiftUI
import UIKit

@main
struct GuardianVisionApp: App {
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                if !showSplash {
                    ContentView()
                        .transition(.opacity)
                }

                if showSplash {
                    SplashAnimationView {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            showSplash = false
                        }
                    }
                    .transition(.opacity)
                }
            }
        }
    }
}

private struct SplashAnimationView: View {
    let onFinished: () -> Void

    @State private var startDate = Date()
    @State private var hasImpacted = false

    @State private var postImpactBallScale: CGFloat = 1.45
    @State private var postImpactBallOpacity: Double = 1.0

    @State private var colorProgress: CGFloat = 0.0
    @State private var blockOffsetY: CGFloat = 0
    @State private var blockScale: CGFloat = 1.0
    @State private var textOpacity: Double = 0.55

    private let bg = Color(red: 11 / 255, green: 16 / 255, blue: 27 / 255)
    private let yellow = Color(red: 255 / 255, green: 214 / 255, blue: 10 / 255)
    private let flightDuration: Double = 1.65

    var body: some View {
        ZStack {
            bg.ignoresSafeArea()

            VStack(spacing: 26) {
                ZStack {
                    ZStack {
                        Image("SplashIcon")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 210, height: 210)
                            .saturation(0.0)
                            .contrast(1.08)
                            .clipShape(RoundedRectangle(cornerRadius: 42))

                        Image("SplashIcon")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 210, height: 210)
                            .clipShape(RoundedRectangle(cornerRadius: 42))
                            .mask(
                                GeometryReader { g in
                                    VStack(spacing: 0) {
                                        LinearGradient(
                                            stops: [
                                                .init(color: .black, location: 0.0),
                                                .init(color: .black, location: 0.80),
                                                .init(color: .clear, location: 1.0)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                        .frame(height: max(0, g.size.height * colorProgress))
                                        Spacer(minLength: 0)
                                    }
                                }
                            )
                    }
                    .scaleEffect(blockScale)
                    .offset(y: blockOffsetY)

                    TimelineView(.animation(paused: hasImpacted)) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(startDate))
                        let state = ballState(at: elapsed)

                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color(red: 1.0, green: 0.92, blue: 0.45), yellow],
                                    center: .topLeading,
                                    startRadius: 2,
                                    endRadius: 16
                                )
                            )
                            .frame(width: 16, height: 16)
                            .shadow(color: yellow.opacity(0.45), radius: 5, y: 2)
                            .scaleEffect(hasImpacted ? postImpactBallScale : state.scale)
                            .opacity(hasImpacted ? postImpactBallOpacity : 1.0)
                            .offset(state.offset)
                            .onChange(of: elapsed >= flightDuration) { _, reached in
                                if reached && !hasImpacted {
                                    triggerImpact()
                                }
                            }
                    }
                }

                Text("Non-sense")
                    .font(.title2.bold())
                    .foregroundColor(.white.opacity(textOpacity))
            }
        }
        .onAppear {
            startDate = Date()
        }
    }

    private func ballState(at elapsed: Double) -> (offset: CGSize, scale: CGFloat) {
        let u = min(1.0, elapsed / flightDuration)

        if u < 0.60 {
            // 하나의 연속 곡선: 화면 9시 바깥 -> 왼쪽 꼭짓점 스침 -> 경사면 타고 맨 위 꼭짓점 통과
            let s = u / 0.60
            let eased = s < 0.5 ? 2 * s * s : 1 - pow(-2 * s + 2, 2) / 2
            let pos = cubicBezier(
                t: eased,
                p0: CGSize(width: -250, height: 6),
                p1: CGSize(width: -105, height: 8),
                p2: CGSize(width: -48, height: -26),
                p3: CGSize(width: -2, height: -72)
            )
            return (pos, 1.0)
        } else if u < 0.83 {
            // 맨 위 꼭짓점에서 멈춤 없이 위로 붕~ 올라가며 커짐
            let s = (u - 0.60) / 0.23
            let eased = 1 - pow(1 - s, 2)
            let pos = quadBezier(
                t: eased,
                p0: CGSize(width: -2, height: -72),
                p1: CGSize(width: 10, height: -108),
                p2: CGSize(width: -2, height: -144)
            )
            return (pos, 1.0 + 0.45 * eased)
        } else {
            // 정점에서 가장 큰 크기(1.45) 유지하며 수직 낙하
            let s = (u - 0.83) / 0.17
            let eased = s * s
            let y = -144 + (78 * eased) // -144 -> -66
            return (CGSize(width: -2, height: y), 1.45)
        }
    }

    private func cubicBezier(t: Double, p0: CGSize, p1: CGSize, p2: CGSize, p3: CGSize) -> CGSize {
        let mt = 1 - t
        let w = mt*mt*mt*p0.width + 3*mt*mt*t*p1.width + 3*mt*t*t*p2.width + t*t*t*p3.width
        let h = mt*mt*mt*p0.height + 3*mt*mt*t*p1.height + 3*mt*t*t*p2.height + t*t*t*p3.height
        return CGSize(width: w, height: h)
    }

    private func quadBezier(t: Double, p0: CGSize, p1: CGSize, p2: CGSize) -> CGSize {
        let mt = 1 - t
        let w = mt*mt*p0.width + 2*mt*t*p1.width + t*t*p2.width
        let h = mt*mt*p0.height + 2*mt*t*p1.height + t*t*p2.height
        return CGSize(width: w, height: h)
    }

    private func triggerImpact() {
        hasImpacted = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        withAnimation(.easeInOut(duration: 0.18)) {
            postImpactBallScale = 0.1
            postImpactBallOpacity = 0.0
        }

        withAnimation(.easeInOut(duration: 0.12)) {
            blockOffsetY = 9
            blockScale = 0.94
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.easeInOut(duration: 0.32)) {
                blockOffsetY = 0
                blockScale = 1.0
            }
        }

        withAnimation(.easeInOut(duration: 0.55)) {
            colorProgress = 1.25
            textOpacity = 1.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            onFinished()
        }
    }
}
