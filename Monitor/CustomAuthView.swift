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
    @State private var alertTitle = "Error"
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack(spacing: 10) {
                        Text(isSignIn ? "Welcome Back" : "Create Account")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Text(isSignIn ? "Sign in to continue" : "Register a new account")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 40)
                    .padding(.bottom, 40)
                    
                    // Form fields
                    VStack(spacing: 20) {
                        // Email field
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Email")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            TextField("Enter your email", text: $email)
                                .keyboardType(.emailAddress)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                                .padding()
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(10)
                        }
                        
                        // Password field
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Password")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            SecureField("Enter your password", text: $password)
                                .padding()
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    // Action buttons
                    VStack(spacing: 16) {
                        Button(action: {
                            handleAuthentication()
                        }) {
                            ZStack {
                                Text(isSignIn ? "Sign In" : "Register")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color.blue)
                                    )
                                    .opacity(isLoading ? 0 : 1)
                                
                                if isLoading {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                        .scaleEffect(1.2)
                                }
                            }
                        }
                        .disabled(email.isEmpty || password.isEmpty || isLoading)
                        .padding(.top, 20)
                        
                        Button(action: {
                            withAnimation {
                                isSignIn.toggle()
                            }
                        }) {
                            Text(isSignIn ? "Don't have an account? Register" : "Already have an account? Sign In")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    Spacer()
                }
                .padding(.horizontal)
            }
            .navigationBarTitle("", displayMode: .inline)
            .navigationBarItems(
                leading: Button(action: {
                    presentationMode.wrappedValue.dismiss()
                }) {
                    Image(systemName: "xmark")
                }
            )
            .alert(isPresented: $showingAlert) {
                Alert(
                    title: Text(alertTitle),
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
                    let (title, message) = handleAuthError(error)
                    alertTitle = title
                    alertMessage = message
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
                    let (title, message) = handleAuthError(error)
                    alertTitle = title
                    alertMessage = message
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
    
    // Improved error handler with more explicit messages and custom titles
    private func handleAuthError(_ error: Error) -> (String, String) {
        let nsError = error as NSError
        let errorCode = AuthErrorCode(_nsError: nsError).code
        
        switch errorCode {
        case .invalidEmail:
            return ("Invalid Email", "Please enter a valid email address format.")
            
        case .emailAlreadyInUse:
            return ("Email Already in Use", "An account with this email already exists. Please sign in instead.")
            
        case .weakPassword:
            return ("Weak Password", "Please use a stronger password. It must be at least 6 characters long.")
            
        case .wrongPassword:
            return ("Incorrect Password", "The password you entered is incorrect. Please try again or reset your password.")
            
        case .userNotFound:
            return ("Account Not Found", "No account exists with this email address. Please check your email or register for a new account.")
            
        case .userDisabled:
            return ("Account Disabled", "This account has been disabled. Please contact support for assistance.")
            
        case .tooManyRequests:
            return ("Too Many Attempts", "Too many unsuccessful sign-in attempts. Please try again later or reset your password.")
            
        case .networkError:
            return ("Network Error", "Unable to connect to the server. Please check your internet connection and try again.")
            
        case .invalidCredential:
            return ("Invalid Credentials", "Your email or password is incorrect. Please check your information and try again.")
            
        default:
            return ("Authentication Error", "An error occurred: \(error.localizedDescription)")
        }
    }
}

struct CustomAuthView_Previews: PreviewProvider {
    static var previews: some View {
        CustomAuthView()
            .environmentObject(MonitorAuth())
    }
}
