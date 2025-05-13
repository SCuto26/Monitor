//
//  MonitorSplashView.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI

struct MonitorSplashView: View {
    var minimumDuration: TimeInterval = 5.0 // Increased from 3.0 to 5.0 seconds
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
    
    // Initial delay before animation starts
    private let initialDelay: Double = 1.0 // 1 second delay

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
                
                    Spacer()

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
        // First delay animation by 1 second (the initialDelay)
        DispatchQueue.main.asyncAfter(deadline: .now() + initialDelay) {
            // Start the animation sequence after the delay
            
            // Animation durations
            let firstLineDuration: Double = 0.8
            let circleDuration: Double = 0.7
            let checkmarkDuration: Double = 0.6
            let textFadeDuration: Double = 0.8
            
            // Draw first line animation
            withAnimation(.easeInOut(duration: firstLineDuration)) {
                drawFirstLine = 1.0
            }
            
            // Circle animation
            withAnimation(.easeInOut(duration: circleDuration).delay(firstLineDuration)) {
                drawCircle = 1.0
            }
            
            // Checkmark animation
            withAnimation(.easeInOut(duration: checkmarkDuration).delay(firstLineDuration + circleDuration)) {
                drawCheckmark = 1.0
            }
            
            // Text fade animation
            withAnimation(.easeIn(duration: textFadeDuration).delay(firstLineDuration + circleDuration + checkmarkDuration * 0.5)) {
                showText = true
            }
            
            // Calculate total animation time and add a pause at the end
            let totalAnimationTime = firstLineDuration + circleDuration + checkmarkDuration + textFadeDuration
            // Adjust minimumDuration to account for the initial delay already applied
            let adjustedMinDuration = max(0, minimumDuration - initialDelay)
            let pauseTime = max(0, adjustedMinDuration - totalAnimationTime)
            
            // Schedule hiding after all animations (plus pause) complete
            DispatchQueue.main.asyncAfter(deadline: .now() + totalAnimationTime + pauseTime) {
                hide()
            }
        }
    }

    func hide() {
        withAnimation(.easeOut(duration: 0.8)) { // Increased fade out duration
            showView = false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { // Match fade out duration
            onComplete?()
        }
    }
}
