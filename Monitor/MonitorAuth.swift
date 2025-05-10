//
//  MonitorAuth.swift
//  Monitor
//
//  Created on 5/5/25.
//

import Foundation
import FirebaseAuth
import FirebaseAuthUI
import FirebaseEmailAuthUI

class MonitorAuth: NSObject, ObservableObject, FUIAuthDelegate {
    let authUI: FUIAuth? = FUIAuth.defaultAuthUI()
    
    // Support for email authentication
    let providers: [FUIAuthProvider] = [
        FUIEmailAuth()
    ]
    
    @Published var user: User?
    @Published var isSigningUp = false  // Track if we're in sign-up mode
    @Published var useCustomAuth = true // Toggle between FirebaseUI and custom auth
    @Published var authError: Error?
    
    override init() {
        super.init()
        
        // Configure FirebaseUI
        authUI?.delegate = self
        authUI?.providers = providers
        
        // Check if user is already signed in
        if let currentUser = Auth.auth().currentUser {
            self.user = currentUser
        }
        
        // Add auth state listener
        Auth.auth().addStateDidChangeListener { [weak self] (_, user) in
            DispatchQueue.main.async {
                self?.user = user
                if user == nil {
                    print("Auth state listener detected sign out - user is now nil")
                }
            }
        }
    }
    
    func authUI(_ authUI: FUIAuth, didSignInWith authDataResult: AuthDataResult?, error: Error?) {
        if let result = authDataResult {
            user = result.user
        }
    }
    
    // Direct Firebase Authentication Methods
    
    // Sign in with email and password
    func signInWithEmail(email: String, password: String, completion: @escaping (Result<User, Error>) -> Void) {
        Auth.auth().signIn(withEmail: email, password: password) { [weak self] (authResult, error) in
            if let error = error {
                self?.authError = error
                completion(.failure(error))
                return
            }
            
            if let user = authResult?.user {
                self?.user = user
                completion(.success(user))
            }
        }
    }
    
    // Create a new user with email and password
    func createUserWithEmail(email: String, password: String, completion: @escaping (Result<User, Error>) -> Void) {
        Auth.auth().createUser(withEmail: email, password: password) { [weak self] (authResult, error) in
            if let error = error {
                self?.authError = error
                completion(.failure(error))
                return
            }
            
            if let user = authResult?.user {
                self?.user = user
                completion(.success(user))
            }
        }
    }
    
    // IMPROVED: Sign out the current user with better error handling and notifications
    func signOut() throws {
        print("MonitorAuth: signOut method called")
        
        // First sign out from Firebase Auth
        try Auth.auth().signOut()
        
        // Then try to sign out from FirebaseUI if available
        if let authUI = authUI {
            try? authUI.signOut()
        }
        
        // Explicitly set user to nil on main thread
        DispatchQueue.main.async { [weak self] in
            print("MonitorAuth: Setting user to nil")
            self?.user = nil
        }
        
        // Post a notification that can be observed by views
        NotificationCenter.default.post(name: NSNotification.Name("UserSignedOut"), object: nil)
        
        print("MonitorAuth: signOut completed")
    }
    
    // For FirebaseUI
    func signIn() {
        isSigningUp = false
    }
    
    func signUp() {
        isSigningUp = true
    }
}
