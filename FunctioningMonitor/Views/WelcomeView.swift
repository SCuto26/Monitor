import SwiftUI

// Animated background view for the welcome screen
struct AnimatedBackgroundView: View {
    // Animation properties
    @State private var animateGradient = false
    
    // Colors - using your existing blue as a base
    let baseBlue = Color(red: 0.5, green: 0.7, blue: 0.9) // Your current blue
    let accentBlue1 = Color(red: 0.4, green: 0.6, blue: 0.95) // Slightly different shade
    let accentBlue2 = Color(red: 0.55, green: 0.75, blue: 0.85) // Another variant
    
    var body: some View {
        LinearGradient(
            colors: [baseBlue, accentBlue1, accentBlue2, baseBlue],
            startPoint: animateGradient ? .topLeading : .bottomTrailing,
            endPoint: animateGradient ? .bottomTrailing : .topLeading
        )
        .ignoresSafeArea()
        .onAppear {
            withAnimation(
                .linear(duration: 10.0)
                .repeatForever(autoreverses: true)
            ) {
                animateGradient.toggle()
            }
        }
    }
}

// Updated WelcomeView with animated background
struct WelcomeView: View {
    @EnvironmentObject var auth: MonitorAuth
    @State private var showingAuthSheet = false
    
    // Colors
    let accentColor = Color(red: 0.1, green: 0.3, blue: 0.7)
    
    var body: some View {
        ZStack {
            // Animated background
            AnimatedBackgroundView()
            
            VStack(spacing: 30) {
                Spacer()
                
                // Logo with image instead of drawing paths
                ImageLogoMark()
                    .frame(width: 200, height: 200)
                
                // App title
                Text("MONITOR")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundColor(Color(red: 0.1, green: 0.2, blue: 0.4))
                
                // Tagline
                Text("Ditch the spreadsheets.")
                    .font(.system(size: 18))
                    .foregroundColor(Color(red: 0.1, green: 0.2, blue: 0.4).opacity(0.8))
                    .padding(.bottom, 20)
    
                Spacer()
                
                // Sign In button with improved styling
                Button(action: {
                    showingAuthSheet = true
                }) {
                    Text("Sign In")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(width: 240, height: 56)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(red: 0.1, green: 0.3, blue: 0.7),
                                    Color(red: 0.1, green: 0.2, blue: 0.5)
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .cornerRadius(16)
                        .shadow(color: Color.black.opacity(0.15), radius: 5, x: 0, y: 3)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                }
                .padding(.bottom, 40)
            }
            .padding()
        }
        .sheet(isPresented: $showingAuthSheet) {
            if auth.useCustomAuth {
                // Use our custom authentication view
                CustomAuthView()
                    .environmentObject(auth)
            } else if let authUI = auth.authUI {
                // Use FirebaseUI
                AuthenticationViewController(authUI: authUI)
            }
        }
    }
}

// Logo mark component using the image asset - unchanged
struct ImageLogoMark: View {
    // Colors
    let backgroundColor = Color(red: 0.1, green: 0.2, blue: 0.4)
    
    var body: some View {
        ZStack {
            // Background circle
            Circle()
                .fill(backgroundColor)
                .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
            
            // Image of logo - you'll need to add this to your Assets.xcassets
            // The image name should match what you've named it in your assets
            Image("MonitorLogo")  // Use the name of your logo image in Assets
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)  // Ensure it's properly sized within the circle
                .padding(30)  // Add padding to center it within the circle
        }
    }
}
