import SwiftUI
import WatchKit

struct ContentView: View {
    @StateObject private var manager = WatchHapticManager.shared
    @State private var isPressing = false

    private var bgColor: Color {
        if manager.isDanger {
            return Color.red.opacity(0.45)
        } else if manager.isWalkingActive {
            return Color(red: 0.04, green: 0.06, blue: 0.11)
        } else {
            return .black
        }
    }

    private var circleColor: Color {
        if manager.isDanger {
            return .red
        } else if manager.isWalkingActive {
            return Color(red: 1.0, green: 0.84, blue: 0.04)
        } else {
            return Color.white.opacity(0.18)
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            Text("Non-sense")
                .font(.caption2.bold())
                .foregroundColor(Color(red: 1.0, green: 0.84, blue: 0.04))

            ZStack {
                Circle()
                    .fill(circleColor)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(isPressing ? 0.95 : 0.35), lineWidth: isPressing ? 5 : 2)
                    )
                    .scaleEffect(isPressing ? 0.93 : 1.0)
                    .animation(.easeInOut(duration: 0.15), value: isPressing)

                VStack(spacing: 2) {
                    Text(manager.isWalkingActive ? "감시 ON" : "시작")
                        .font(.headline.bold())
                        .foregroundColor(manager.isWalkingActive && !manager.isDanger ? .black : .white)

                    Text("1초 길게")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(manager.isWalkingActive && !manager.isDanger ? .black.opacity(0.7) : .white.opacity(0.75))
                }
            }
            .frame(width: 110, height: 110)
            .contentShape(Circle())
            .onLongPressGesture(
                minimumDuration: 1.0,
                pressing: { pressing in
                    isPressing = pressing
                },
                perform: {
                    WKInterfaceDevice.current().play(.click)
                    manager.toggleWalkingMode()
                }
            )

            Text(manager.lastLabel)
                .font(.footnote.weight(.semibold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 4)
        .background(bgColor.ignoresSafeArea())
    }
}
