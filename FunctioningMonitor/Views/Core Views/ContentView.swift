//
//  ContentView.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var auth: MonitorAuth
    
    var body: some View {
        if auth.user != nil {
            // User is authenticated, show the main interface
            HomeView()
        } else {
            // User is not authenticated, show the welcome screen
            WelcomeView()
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
