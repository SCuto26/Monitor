//
//  ContentView.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI
import Firebase

struct ContentView: View {
    @EnvironmentObject var auth: MonitorAuth
    @EnvironmentObject var applicationService: ApplicationService
    
    // For debugging auth state
    @State private var lastAuthState: Bool? = nil
    
    var body: some View {
        Group {
            if auth.user != nil {
                // User is authenticated, show the main interface
                HomeView()
                    .transition(.opacity)
                    .onDisappear {
                        // Ensure services are cleaned up when view disappears
                        applicationService.removeListener()
                    }
            } else {
                // User is not authenticated, show the welcome screen
                WelcomeView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut, value: auth.user != nil)
        .onChange(of: auth.user != nil) { newValue in
            if lastAuthState != newValue {
                print("ContentView: Auth state changed to \(newValue ? "signed in" : "signed out")")
                lastAuthState = newValue
                
                // If signed out, ensure cleanup
                if !newValue {
                    applicationService.removeListener()
                }
            }
        }
        .onAppear {
            // Log initial auth state
            let isSignedIn = auth.user != nil
            print("ContentView appeared with user \(isSignedIn ? "signed in" : "signed out")")
            lastAuthState = isSignedIn
        }
        // Add an observer for the UserSignedOut notification
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("UserSignedOut"))) { _ in
            print("ContentView: Received UserSignedOut notification")
            // Ensure views update immediately
            DispatchQueue.main.async {
                // Force any necessary cleanup
                applicationService.removeListener()
            }
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(MonitorAuth())
            .environmentObject(ApplicationService())
    }
}
