import SwiftUI

@main
struct MonitorApp: App {
    // Connect with the UIApplicationDelegate for Firebase
    @UIApplicationDelegateAdaptor(MonitorAppDelegate.self) var appDelegate
    
    // State to control splash screen display
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            // Display splash screen or main content based on state
            if showSplash {
                MonitorSplashView(onComplete: {
                    withAnimation {
                        showSplash = false
                    }
                })
            } else {
                ContentView()
                    .environmentObject(MonitorAuth())
                    .environmentObject(ApplicationService())
                    .onOpenURL { url in
                        // Handle any incoming URLs if needed
                        print("Received URL: \(url)")
                    }
            }
        }
    }
}
