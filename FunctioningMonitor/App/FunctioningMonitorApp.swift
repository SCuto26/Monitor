//
//  FunctioningMonitorApp.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI
import Firebase

@main
struct MonitorApp: App {
    // Connect with the UIApplicationDelegate for Firebase
    @UIApplicationDelegateAdaptor(MonitorAppDelegate.self) var appDelegate
    
    // Add state for splash screen
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            Group {
                if showSplash {
                    // Show only splash screen
                    MonitorSplashView(minimumDuration: 3.0) {
                        withAnimation {
                            showSplash = false
                            
                            // Post notification to refresh applications after splash completes
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                NotificationCenter.default.post(name: NSNotification.Name("RefreshApplicationsAfterSplash"), object: nil)
                            }
                        }
                    }
                } else {
                    // Show content after splash completes
                    ContentView()
                        .environmentObject(MonitorAuth())
                        .environmentObject(ApplicationService())
                }
            }
        }
    }
}
