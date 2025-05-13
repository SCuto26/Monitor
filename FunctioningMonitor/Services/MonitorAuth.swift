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
    @Published var isSigningUp = false  // Track if in sign-up mode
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
    
    // Sign out the current user
    func signOut() throws {
        try Auth.auth().signOut()
        try? authUI?.signOut()
        user = nil
    }
    
    // For FirebaseUI
    func signIn() {
        isSigningUp = false
    }
    
    func signUp() {
        isSigningUp = true
    }
}
