//
//  CustomAuthView.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI
import FirebaseAuth

struct CustomAuthView: View {
    @EnvironmentObject var auth: MonitorAuth
    @Environment(\.presentationMode) var presentationMode
    
    @State private var email = ""
    @State private var password = ""
    @State private var isSignIn = true
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isLoading = false
    
    // Updated colors to be slightly lighter than the welcome view
    let backgroundColor = Color(red: 0.75, green: 0.88, blue: 0.98) // Lighter blue background
    let darkBlue = Color(red: 0.1, green: 0.2, blue: 0.4) // Dark blue for text
    let accentBlue = Color(red: 0.1, green: 0.3, blue: 0.7) // Accent color for buttons
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background color - slightly lighter than WelcomeView
                backgroundColor.edgesIgnoringSafeArea(.all)
                
                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        VStack(spacing: 12) {
                            Text(isSignIn ? "Welcome Back" : "Create Account")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundColor(darkBlue)
                            
                            Text(isSignIn ? "Sign in to continue" : "Register a new account")
                                .font(.system(size: 18))
                                .foregroundColor(darkBlue.opacity(0.8))
                        }
                        .padding(.top, 40)
                        .padding(.bottom, 40)
                        
                        // Form fields
                        VStack(spacing: 24) {
                            // Email field
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Email")
                                    .font(.subheadline)
                                    .foregroundColor(darkBlue)
                                
                                TextField("Enter your email", text: $email)
                                    .keyboardType(.emailAddress)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                                    .padding()
                                    .background(Color.white)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                    )
                            }
                            
                            // Password field
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Password")
                                    .font(.subheadline)
                                    .foregroundColor(darkBlue)
                                
                                SecureField("Enter your password", text: $password)
                                    .padding()
                                    .background(Color.white)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                    )
                            }
                        }
                        .padding(.horizontal, 24)
                        
                        // Action buttons
                        VStack(spacing: 20) {
                            Button(action: {
                                handleAuthentication()
                            }) {
                                ZStack {
                                    // Button styling to match WelcomeView
                                    LinearGradient(
                                        gradient: Gradient(colors: [
                                            accentBlue,
                                            darkBlue
                                        ]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    .frame(height: 56)
                                    .cornerRadius(16)
                                    .shadow(color: Color.black.opacity(0.15), radius: 5, x: 0, y: 3)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.white.opacity(0.3), lineWidth: 1)
                                    )
                                    
                                    if isLoading {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(1.2)
                                    } else {
                                        Text(isSignIn ? "Sign In" : "Register")
                                            .font(.headline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                            .disabled(email.isEmpty || password.isEmpty || isLoading)
                            .padding(.horizontal, 24)
                            .padding(.top, 20)
                            
                            Button(action: {
                                withAnimation {
                                    isSignIn.toggle()
                                }
                            }) {
                                Text(isSignIn ? "Don't have an account? Register" : "Already have an account? Sign In")
                                    .font(.subheadline)
                                    .foregroundColor(accentBlue)
                                    .fontWeight(.medium)
                            }
                            .padding(.top, 8)
                        }
                        
                        Spacer(minLength: 60)
                    }
                    .padding(.horizontal)
                }
            }
            .navigationBarTitle("", displayMode: .inline)
            .navigationBarItems(
                leading: Button(action: {
                    presentationMode.wrappedValue.dismiss()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(darkBlue)
                        .padding(10)
                        .background(Color.white.opacity(0.8))
                        .clipShape(Circle())
                }
                .padding(.top, 12)
            )
            .alert(isPresented: $showingAlert) {
                Alert(
                    title: Text("Authentication Error"),
                    message: Text(alertMessage),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }
    
    private func handleAuthentication() {
        isLoading = true
        
        if isSignIn {
            // Sign in
            Auth.auth().signIn(withEmail: email, password: password) { authResult, error in
                isLoading = false
                
                if let error = error {
                    alertMessage = self.handleAuthError(error)
                    showingAlert = true
                    return
                }
                
                if let user = authResult?.user {
                    auth.user = user
                    presentationMode.wrappedValue.dismiss()
                }
            }
        } else {
            // Sign up
            Auth.auth().createUser(withEmail: email, password: password) { authResult, error in
                isLoading = false
                
                if let error = error {
                    alertMessage = self.handleAuthError(error)
                    showingAlert = true
                    return
                }
                
                if let user = authResult?.user {
                    auth.user = user
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
    }
    
    private func handleAuthError(_ error: Error) -> String {
        let nsError = error as NSError
        let errorCode = AuthErrorCode(_nsError: nsError).code
        
        switch errorCode {
        case .invalidEmail:
            return "The email address is badly formatted."
        case .emailAlreadyInUse:
            return "The email address is already in use by another account. Please sign in instead."
        case .weakPassword:
            return "The password must be 6 characters long or more."
        case .wrongPassword:
            return "The password is invalid. Please try again."
        case .userNotFound:
            return "No account found with this email. Please register first."
        case .tooManyRequests:
            return "Too many unsuccessful attempts. Please try again later."
        case .networkError:
            return "Network error. Please check your connection and try again."
        default:
            return "An error occurred: \(error.localizedDescription)"
        }
    }
}
