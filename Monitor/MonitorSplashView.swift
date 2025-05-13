import SwiftUI

struct MonitorSplashView: View {
    let minimumDuration: TimeInterval = 3.0
    var onComplete: (() -> Void)?

    @State private var drawFirstLine = 0.0
    @State private var drawSecondLine = 0.0
    @State private var drawThirdLine = 0.0
    @State private var drawFourthLine = 0.0
    @State private var drawCircle = 0.0
    @State private var drawCheckmark = 0.0
    @State private var showText = false
    @State private var showView = true

    // Colors
    let backgroundColor = Color(red: 0.1, green: 0.2, blue: 0.4)
    let lineColor = Color.white
    let circleColor = Color.white
    let checkmarkColor = Color.white

    // Line parameters
    let lineWidth: CGFloat = 30
    let lineSpacing: CGFloat = 15

    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    // Base points
                    let point1 = CGPoint(x: 60, y: 260)
                    let point2 = CGPoint(x: 130, y: 100)
                    let point3 = CGPoint(x: 200, y: 260)
                    let point4 = CGPoint(x: 270, y: 100)
                    let point5 = CGPoint(x: 305, y: 180)

                    // Draw M lines
                    Path { path in
                        path.move(to: point1)
                        path.addLine(to: point2)
                        path.addLine(to: point3)
                        path.addLine(to: point4)
                        path.addLine(to: point5) // Half segment connecting to the circle
                    }
                    .trim(from: 0, to: drawFirstLine)
                    .stroke(lineColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

                    // Draw Circle with Checkmark
                    Circle()
                        .trim(from: 0, to: drawCircle)
                        .stroke(circleColor, style: StrokeStyle(lineWidth: 15, lineCap: .round))
                        .frame(width: 70, height: 70) // Significantly smaller
                        .offset(x: 115, y: 80) // Just under point5

                    Path { path in
                        path.move(to: CGPoint(x: 300, y: 255))
                            path.addLine(to: CGPoint(x: 310, y: 265))
                            path.addLine(to: CGPoint(x: 330, y: 235))
                    }
                    .trim(from: 0, to: drawCheckmark)
                    .stroke(checkmarkColor, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))

                    Text("Monitor")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundColor(.white)
                        .offset(y: 150)
                        .opacity(showText ? 1 : 0)

                    Text("Track It All")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.8))
                        .offset(y: 185)
                        .opacity(showText ? 1 : 0)
                }
                .frame(width: 400, height: 350)
            }
        }
        .onAppear {
            startAnimation()
        }
        .opacity(showView ? 1 : 0)
    }

    func startAnimation() {
        withAnimation(.easeInOut(duration: 0.6)) {
            drawFirstLine = 1.0
        }
        
        withAnimation(.easeInOut(duration: 0.5).delay(0.6)) {
            drawCircle = 1.0
        }
        
        withAnimation(.easeInOut(duration: 0.4).delay(1.1)) {
            drawCheckmark = 1.0
        }

        withAnimation(.easeIn(duration: 0.5).delay(1.5)) {
            showText = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + max(minimumDuration, 2.0)) {
            hide()
        }
    }

    func hide() {
        withAnimation(.easeOut(duration: 0.5)) {
            showView = false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            onComplete?()
        }
    }
}


