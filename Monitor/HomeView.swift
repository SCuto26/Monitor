//
//  HomeView.swift
//  Monitor
//
//  Simple search bar implementation for filtering applications
//

import SwiftUI
import Firebase

struct HomeView: View {
    @EnvironmentObject var auth: MonitorAuth
    @EnvironmentObject var applicationService: ApplicationService
    
    @State private var showingAddSheet = false
    @State private var applicationCount = 0
    @State private var isLoading = false
    @State private var showingSignOutAlert = false
    
    // Edit mode states
    @State private var isInEditMode = false
    @State private var showingEditSheet = false
    @State private var selectedApplicationForEdit: Application? = nil
    
    // Delete mode states
    @State private var isInDeleteMode = false
    @State private var selectedApplicationIds = Set<String>()
    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false
    @State private var deletionError: Error?
    @State private var showDeletionError = false
    
    // Search state
    @State private var searchText = ""
    @State private var isSearching = false
    
    // Direct Firestore reference for batch operations
    private let db = Firestore.firestore()
    
    // Initialize the view with getting the application count
    private func initializeView() {
        isLoading = true
        
        // Fetch application count
        Task {
            let count = await applicationService.countApplications()
            DispatchQueue.main.async {
                applicationCount = count
                isLoading = false
            }
        }
        
        // Setup listener for real-time updates
        applicationService.setupListener()
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // App title and count
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Monitor")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("Number of Applications Sent: \(applicationCount)")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    
                    Spacer()
                    
                    // Edit mode button
                    Button(action: {
                        withAnimation {
                            isInEditMode.toggle()
                            // Exit delete mode if active
                            if isInDeleteMode {
                                isInDeleteMode = false
                                selectedApplicationIds.removeAll()
                            }
                        }
                    }) {
                        Image(systemName: isInEditMode ? "pencil.circle.fill" : "pencil")
                            .font(.system(size: 18))
                            .frame(width: 35, height: 35)
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                            .foregroundColor(isInEditMode ? .blue : .primary)
                    }
                    .padding(.horizontal, 5)
                    
                    // Delete mode toggle button
                    Button(action: {
                        withAnimation {
                            // Toggle delete mode (enter or exit)
                            isInDeleteMode.toggle()
                            
                            // Clear selections when exiting
                            if !isInDeleteMode {
                                selectedApplicationIds.removeAll()
                            }
                            
                            // Exit edit mode if active
                            if isInEditMode {
                                isInEditMode = false
                            }
                        }
                    }) {
                        Image(systemName: isInDeleteMode ? "xmark" : "minus")
                            .font(.system(size: 18))
                            .frame(width: 35, height: 35)
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                            .foregroundColor(isInDeleteMode ? .red : .primary)
                    }
                    .padding(.horizontal, 5)
                    
                    // Add button
                    Button(action: {
                        showingAddSheet = true
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 18))
                            .frame(width: 35, height: 35)
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                            .foregroundColor(.primary)
                    }
                }
                .padding([.horizontal, .top])
                
                // Edit mode instruction - appears when in edit mode
                if isInEditMode {
                    Text("Tap a card to edit")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(10)
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // Delete confirmation button - appears when items are selected
                if isInDeleteMode && !selectedApplicationIds.isEmpty {
                    Button(action: {
                        showDeleteConfirmation = true
                    }) {
                        HStack {
                            Image(systemName: "trash")
                            Text("Delete Selected (\(selectedApplicationIds.count))")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(Color.red)
                        .cornerRadius(10)
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // SIMPLE SEARCH BAR
                HStack {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.gray)
                        
                        TextField("Search applications", text: $searchText)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .onChange(of: searchText) { newValue in
                                if newValue.isEmpty {
                                    // Reset search if field is cleared
                                    applicationService.resetFilters()
                                } else {
                                    // Apply search
                                    applicationService.searchApplications(query: newValue)
                                }
                            }
                        
                        if !searchText.isEmpty {
                            Button(action: {
                                searchText = ""
                                applicationService.resetFilters()
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.gray.opacity(0.1))
                    )
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 12)
                
                // Main content - List of applications or loading indicator
                if isLoading || applicationService.isLoading || isDeleting {
                    Spacer()
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                        
                        if isDeleting {
                            Text("Deleting applications...")
                        } else {
                            Text("Loading applications...")
                        }
                    }
                    Spacer()
                } else if applicationService.applications.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "tray")
                            .font(.system(size: 60))
                            .foregroundColor(.gray.opacity(0.5))
                        
                        if !searchText.isEmpty {
                            Text("No matching applications")
                                .font(.headline)
                            
                            Text("Try a different search term")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            
                            Button(action: {
                                searchText = ""
                                applicationService.resetFilters()
                            }) {
                                Text("Clear Search")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color.blue)
                                    )
                            }
                            .padding(.top, 16)
                        } else {
                            Text("No applications yet")
                                .font(.headline)
                            
                            Text("Tap the + button to add your first application")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            
                            Button(action: {
                                showingAddSheet = true
                            }) {
                                Text("Add Application")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color.blue)
                                    )
                            }
                            .padding(.top, 16)
                        }
                    }
                    Spacer()
                } else {
                    // Applications list with integrated delete checkboxes
                    ScrollView {
                        LazyVStack(spacing: 20) {
                            ForEach(applicationService.applications) { application in
                                HStack(spacing: 4) {
                                    // Delete checkbox (only visible in delete mode)
                                    if isInDeleteMode {
                                        Button(action: {
                                            toggleApplicationSelection(application.id)
                                        }) {
                                            Image(systemName: selectedApplicationIds.contains(application.id) ? "checkmark.square.fill" : "square")
                                                .font(.system(size: 22))
                                                .foregroundColor(selectedApplicationIds.contains(application.id) ? .red : .gray)
                                                .frame(width: 44, height: 44)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(BorderlessButtonStyle())
                                        .transition(.move(edge: .leading).combined(with: .opacity))
                                    }
                                    
                                    // Application card
                                    ApplicationCard(application: application)
                                        .onTapGesture {
                                            if isInEditMode {
                                                // Select this application for editing
                                                selectedApplicationForEdit = application
                                                showingEditSheet = true
                                            } else if isInDeleteMode {
                                                // Toggle selection if in delete mode
                                                toggleApplicationSelection(application.id)
                                            }
                                        }
                                        .onAppear {
                                            // If this is the last application, try to load more
                                            if application.id == applicationService.applications.last?.id &&
                                               applicationService.hasMoreApplications {
                                                loadMoreApplications()
                                            }
                                        }
                                        .overlay(
                                            Group {
                                                if isInEditMode {
                                                    // Just the blue outline for edit mode
                                                    RoundedRectangle(cornerRadius: 12)
                                                        .stroke(Color.blue, lineWidth: 2)
                                                } else if isInDeleteMode && selectedApplicationIds.contains(application.id) {
                                                    // Red outline for selected items in delete mode
                                                    RoundedRectangle(cornerRadius: 12)
                                                        .stroke(Color.red, lineWidth: 2)
                                                }
                                            }
                                        )
                                }
                                .animation(.spring(), value: isInDeleteMode)
                                .animation(.spring(), value: isInEditMode)
                                .animation(.spring(), value: selectedApplicationIds)
                            }
                            
                            // Loading indicator for pagination
                            if applicationService.hasMoreApplications {
                                ProgressView()
                                    .padding()
                                    .onAppear {
                                        loadMoreApplications()
                                    }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .padding(.bottom, 80)
                    }
                }
                
                // Bottom toolbar with Sign Out button
                ZStack {
                    // Background
                    Rectangle()
                        .fill(Color.gray.opacity(0.05))
                        .ignoresSafeArea(edges: .bottom)
                    
                    // Centered Sign Out button
                    Button(action: {
                        showingSignOutAlert = true
                    }) {
                        HStack {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                            Text("Sign Out")
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(
                            Capsule()
                                .fill(Color.red.opacity(0.2))
                        )
                        .foregroundColor(.red)
                    }
                    .padding(.vertical, 8)
                }
                .frame(height: 60)
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingAddSheet) {
                AddApplicationView(isPresented: $showingAddSheet, onSave: {
                    // Refresh count after adding
                    Task {
                        let count = await applicationService.countApplications()
                        DispatchQueue.main.async {
                            applicationCount = count
                        }
                    }
                })
            }
            .sheet(isPresented: $showingEditSheet) {
                if let application = selectedApplicationForEdit {
                    EditApplicationView(
                        isPresented: $showingEditSheet,
                        application: application,
                        onSave: {
                            // Exit edit mode after editing
                            isInEditMode = false
                        }
                    )
                }
            }
            .onAppear {
                initializeView()
            }
            .onDisappear {
                applicationService.removeListener()
            }
            .alert(isPresented: $showingSignOutAlert) {
                Alert(
                    title: Text("Sign Out"),
                    message: Text("Are you sure you want to sign out?"),
                    primaryButton: .destructive(Text("Sign Out")) {
                        signOut()
                    },
                    secondaryButton: .cancel()
                )
            }
            .alert(isPresented: $showDeleteConfirmation) {
                Alert(
                    title: Text("Confirm Delete"),
                    message: Text("Are you sure you want to delete \(selectedApplicationIds.count) selected application(s)? This action cannot be undone."),
                    primaryButton: .destructive(Text("Delete")) {
                        deleteSelectedApplications()
                    },
                    secondaryButton: .cancel()
                )
            }
            .alert("Error Deleting Applications", isPresented: $showDeletionError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(deletionError?.localizedDescription ?? "An unknown error occurred")
            }
        }
    }
    
    // MARK: - Actions
    
    // Toggle application selection for deletion
    private func toggleApplicationSelection(_ applicationId: String) {
        withAnimation {
            if selectedApplicationIds.contains(applicationId) {
                selectedApplicationIds.remove(applicationId)
            } else {
                selectedApplicationIds.insert(applicationId)
            }
        }
    }
    
    // Delete selected applications
    private func deleteSelectedApplications() {
        guard !selectedApplicationIds.isEmpty else { return }
        
        isDeleting = true
        let idsToDelete = Array(selectedApplicationIds)
        
        Task {
            do {
                guard let currentUser = Auth.auth().currentUser else {
                    throw NSError(domain: "Auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
                }
                
                // Use Firestore batch for optimal performance
                let batch = db.batch()
                var deletedCount = 0
                
                // Process each ID
                for applicationId in idsToDelete {
                    do {
                        let docRef = db.collection("applications").document(applicationId)
                        let document = try await docRef.getDocument()
                        
                        guard let data = document.data(),
                              let userId = data["userId"] as? String else {
                            print("Document data missing for ID: \(applicationId)")
                            continue
                        }
                        
                        // Only delete if current user is the owner
                        if currentUser.uid == userId {
                            batch.deleteDocument(docRef)
                            deletedCount += 1
                        }
                    } catch {
                        print("Error checking document \(applicationId): \(error.localizedDescription)")
                    }
                }
                
                // Commit the batch if there are documents to delete
                if deletedCount > 0 {
                    try await batch.commit()
                    
                    // Update UI
                    await MainActor.run {
                        // Clear selection
                        selectedApplicationIds.removeAll()
                        
                        // Exit delete mode
                        isInDeleteMode = false
                        
                        // Refresh data
                        applicationService.setupListener()
                        
                        // Update application count
                        Task {
                            let count = await applicationService.countApplications()
                            await MainActor.run {
                                applicationCount = count
                                isDeleting = false
                            }
                        }
                    }
                } else {
                    await MainActor.run {
                        isDeleting = false
                        deletionError = NSError(domain: "App", code: 404, userInfo: [NSLocalizedDescriptionKey: "No applications were deleted. Make sure you have permission to delete these items."])
                        showDeletionError = true
                    }
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    deletionError = error
                    showDeletionError = true
                }
            }
        }
    }
    
    // Sign out function - FIXED VERSION
    private func signOut() {
        print("Starting sign out process")
        
        // Sign out and clear state in one go
        do {
            // First, remove any listeners that might be causing issues
            applicationService.removeListener()
            
            // Try Firebase Auth sign out
            try Auth.auth().signOut()
            
            // Directly set the auth.user to nil to force UI update
            DispatchQueue.main.async {
                auth.user = nil
                print("User set to nil manually")
            }
            
            // This is the most direct way - just quit and restart the app
            print("Forcing app reset")
            exit(0)
        } catch {
            print("Error signing out: \(error.localizedDescription)")
        }
    }
    
    private func loadMoreApplications() {
        guard !applicationService.isLoading && applicationService.hasMoreApplications else { return }
        
        Task {
            do {
                try await applicationService.fetchMoreApplications()
            } catch {
                print("Error loading more applications: \(error)")
            }
        }
    }
}
