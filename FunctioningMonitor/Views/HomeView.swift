//
//  HomeView.swift
//  Monitor
//
//  Updated with filter button and improved UI
//

import SwiftUI
import Firebase

struct HomeView: View {
    @EnvironmentObject var auth: MonitorAuth
    @EnvironmentObject var applicationService: ApplicationService
    
    @State private var showingAddSheet = false
    @State private var showingFilterSheet = false
    @State private var applicationCount = 0
    @State private var isLoading = false
    @State private var showingSignOutAlert = false
    
    // Edit mode functionality
    @State private var isInEditMode = false
    @State private var showingEditSheet = false
    @State private var selectedApplicationForEdit: Application? = nil
    
    // Delete mode functionality
    @State private var isInDeleteMode = false
    @State private var selectedApplicationForDelete: Application? = nil
    @State private var showingDeleteAlert = false
    @State private var isDeleting = false
    
    // Search state
    @State private var searchText = ""
    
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
    
    // Check if any filter is active
    private var isFilterActive: Bool {
        return applicationService.companyFilter != nil ||
               applicationService.roleFilter != nil ||
               applicationService.statusFilter != nil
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
                    
                    // Filter button - NEW BUTTON
                    Button(action: {
                        showingFilterSheet = true
                    }) {
                        Image(systemName: isFilterActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                            .font(.system(size: 18))
                            .frame(width: 35, height: 35)
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                            .foregroundColor(isFilterActive ? .blue : .primary)
                    }
                    .padding(.horizontal, 5)
                    
                    // Edit button
                    Button(action: {
                        // Exit delete mode if active
                        if isInDeleteMode {
                            isInDeleteMode = false
                        }
                        
                        // Toggle edit mode
                        withAnimation {
                            isInEditMode.toggle()
                        }
                    }) {
                        Image(systemName: isInEditMode ? "pencil.circle.fill" : "pencil")
                            .font(.system(size: 18))
                            .frame(width: 35, height: 35)
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                            .foregroundColor(isInEditMode ? .blue : .primary)
                    }
                    .padding(.horizontal, 5)
                    
                    // Delete button
                    Button(action: {
                        // Exit edit mode if active
                        if isInEditMode {
                            isInEditMode = false
                        }
                        
                        // Toggle delete mode
                        withAnimation {
                            isInDeleteMode.toggle()
                        }
                    }) {
                        Image(systemName: isInDeleteMode ? "minus.circle.fill" : "minus")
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
                    .padding(.horizontal, 5)
                }
                .padding([.horizontal, .top])
                
                // Filter info bar (shows when filters are active)
                if isFilterActive {
                    filterInfoBar
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // Edit mode instruction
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
                
                // Delete mode instruction
                if isInDeleteMode {
                    Text("Tap a card to delete")
                        .font(.subheadline)
                        .foregroundColor(.red)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(10)
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                // Main content
                if isLoading || applicationService.isLoading {
                    Spacer()
                    ProgressView("Loading applications...")
                    Spacer()
                } else if applicationService.applications.isEmpty {
                    Spacer()
                    emptyStateView
                    Spacer()
                } else {
                    // Applications list
                    applicationsListView
                }
                
                // Sign out button at the bottom
                VStack(spacing: 0) {
                    Divider()
                        .padding(.bottom, 8)
                    
                    Button(action: {
                        showingSignOutAlert = true
                    }) {
                        HStack {
                            Image(systemName: "arrow.right.square")
                                .font(.system(size: 16))
                            Text("Sign Out")
                                .fontWeight(.medium)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(Color.red)
                                .overlay(
                                    Capsule()
                                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                )
                        )
                        .shadow(color: Color.black.opacity(0.1), radius: 2, x: 0, y: 1)
                        .padding(.bottom, 16)
                    }
                }
                .frame(maxWidth: .infinity)
                .background(Color.gray.opacity(0.05))
                .padding(.top, 8)
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingAddSheet) {
                AddApplicationView(isPresented: $showingAddSheet, onSave: {
                    // Refresh listener to ensure immediate UI updates
                    applicationService.removeListener()
                    applicationService.setupListener()
                    
                    // Refresh count after adding
                    Task {
                        let count = await applicationService.countApplications()
                        DispatchQueue.main.async {
                            applicationCount = count
                        }
                    }
                })
            }
            .sheet(isPresented: $showingFilterSheet) {
                // New FilterView
                FilterView()
                    .environmentObject(applicationService)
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
            // Deletion alert
            .onChange(of: selectedApplicationForDelete) { newValue in
                if newValue != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        showingDeleteAlert = true
                    }
                }
            }
            .alert("Delete Application", isPresented: $showingDeleteAlert) {
                Button("Cancel", role: .cancel) {
                    selectedApplicationForDelete = nil
                }
                Button("Delete", role: .destructive) {
                    if let application = selectedApplicationForDelete {
                        deleteApplication(application)
                    }
                }
            } message: {
                Text("Are you sure you want to delete the application for \(selectedApplicationForDelete?.roleName ?? "") at \(selectedApplicationForDelete?.companyName ?? "")? This action cannot be undone.")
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
            // Refresh notification after splash screen
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("RefreshApplicationsAfterSplash"))) { _ in
                applicationService.removeListener()
                applicationService.setupListener()
                
                // Also refresh application count
                Task {
                    let count = await applicationService.countApplications()
                    DispatchQueue.main.async {
                        applicationCount = count
                    }
                }
            }
            // Deletion progress overlay
            .overlay(
                ZStack {
                    if isDeleting {
                        Color.black.opacity(0.3)
                            .edgesIgnoringSafeArea(.all)
                        VStack {
                            ProgressView()
                                .scaleEffect(1.5)
                            Text("Deleting application...")
                                .foregroundColor(.white)
                                .padding(.top, 10)
                        }
                    }
                }
            )
        }
    }
    
    // MARK: - UI Components
    
    // Filter info bar - shows current active filter
    private var filterInfoBar: some View {
        HStack {
            if let companyFilter = applicationService.companyFilter {
                filterPill(text: "Company: \(companyFilter)", color: .blue)
            } else if let roleFilter = applicationService.roleFilter {
                filterPill(text: "Role: \(roleFilter)", color: .purple)
            } else if let statusFilter = applicationService.statusFilter {
                filterPill(text: "Status: \(statusFilter.rawValue)", color: statusColor(statusFilter))
            }
            
            Spacer()
            
            Button(action: {
                withAnimation {
                    applicationService.resetFilters()
                }
            }) {
                Text("Clear")
                    .font(.footnote)
                    .foregroundColor(.red)
            }
            .padding(.trailing, 4)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.gray.opacity(0.1))
    }
    
    // Filter pill
    private func filterPill(text: String, color: Color) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundColor(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(color.opacity(0.1))
                    .overlay(
                        Capsule()
                            .stroke(color.opacity(0.3), lineWidth: 1)
                    )
            )
    }
    
    // Empty state view
    private var emptyStateView: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))
            
            if isFilterActive {
                Text("No matching applications")
                    .font(.headline)
                
                Text("Try a different filter")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Button(action: {
                    withAnimation {
                        applicationService.resetFilters()
                    }
                }) {
                    Text("Clear Filters")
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
    }
    
    // Applications list view
    private var applicationsListView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(applicationService.applications) { application in
                    ApplicationCard(application: application)
                        .onTapGesture {
                            handleCardTap(application)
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
                                    // Blue outline for edit mode
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.blue, lineWidth: 2)
                                } else if isInDeleteMode {
                                    // Red outline for delete mode
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.red, lineWidth: 2)
                                }
                            }
                        )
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
    
    // MARK: - Actions
    
    // Handle card tap based on current mode
    private func handleCardTap(_ application: Application) {
        if isInEditMode {
            // Edit mode - select for editing
            selectedApplicationForEdit = application
            showingEditSheet = true
        } else if isInDeleteMode {
            // Delete mode - select for deletion directly
            selectedApplicationForDelete = application
        }
    }
    
    // Delete application
    private func deleteApplication(_ application: Application) {
        isDeleting = true
        
        Task {
            do {
                try await applicationService.deleteApplication(applicationId: application.id)
                
                // Run UI updates on the main thread
                await MainActor.run {
                    isDeleting = false
                    selectedApplicationForDelete = nil
                    isInDeleteMode = false // Exit delete mode after successful deletion
                    
                    // Update application count
                    Task {
                        let count = await applicationService.countApplications()
                        DispatchQueue.main.async {
                            applicationCount = count
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    selectedApplicationForDelete = nil
                }
            }
        }
    }
    
    // Sign out
    private func signOut() {
        // Clean up the application service listener before signing out
        applicationService.removeListener()
        
        do {
            try auth.signOut()
        } catch {
            print("Error signing out: \(error.localizedDescription)")
        }
    }
    
    // Load more applications (pagination)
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
    
    // Helper function for status colors
    private func statusColor(_ status: ApplicationStatus) -> Color {
        switch status {
        case .waiting:
            return Color.orange
        case .interview:
            return Color.purple
        case .rejected:
            return Color.red
        case .accepted:
            return Color.green
        case .offer:
            return Color.blue
        }
    }
}
