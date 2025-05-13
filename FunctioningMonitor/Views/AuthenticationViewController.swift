//
//  AuthenticationViewController.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI
import UIKit
import FirebaseAuthUI

struct AuthenticationViewController: UIViewControllerRepresentable {
    var authUI: FUIAuth
    
    func makeUIViewController(context: Context) -> UINavigationController {
        let authViewController = authUI.authViewController()
        
        // Customize the appearance
        authViewController.navigationBar.tintColor = .systemBlue
        
        // This ensures the navigation controller doesn't allow dismissal by swiping down
        if #available(iOS 13.0, *) {
            authViewController.isModalInPresentation = true
        }
        
        return authViewController
    }
    
    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {
        // No updates needed
    }
}
