//
//  WelcomeView.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI
import FirebaseAuthUI

struct WelcomeView: View {
    @EnvironmentObject var auth: MonitorAuth
    @State private var showingAuthSheet = false
    
    var body: some View {
        VStack {
            Spacer()
            
            Text("Monitor")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.bottom, 10)
            
            Text("Track Your Job Applications")
                .font(.subheadline)
                .foregroundColor(.gray)
            
            Spacer()
            
            Button(action: {
                showingAuthSheet = true
            }) {
                Text("Sign In")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(width: 220, height: 60)
                    .background(Color.blue)
                    .cornerRadius(15)
            }
            .padding(.bottom, 50)
        }
        .padding()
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
