//
//  EditApplicationView.swift
//  Monitor
//
//  Updated with auto-select timer for logos
//

import SwiftUI
import Firebase

struct EditApplicationView: View {
    @EnvironmentObject var auth: MonitorAuth
    @EnvironmentObject var applicationService: ApplicationService
    
    @Binding var isPresented: Bool
    let application: Application
    var onSave: () -> Void
    
    // Form fields
    @State private var companyName: String
    @State private var roleName: String
    @State private var selectedStatus: ApplicationStatus
    @State private var dateApplied: Date
    @State private var jobListingURL: String
    
    // Logo search
    @State private var isSearchingLogo = false
    @State private var logoSearchResults: [LogoSearchResult] = []
    @State private var selectedLogo: LogoSearchResult?
    @State private var showLogoSearch = false
    @State private var logoSearchTimer: Timer?
    @State private var selectionInProgress = false // Added to track if selection is in progress
    @State private var autoSelectTimer: Timer? // New timer for auto-selection
    
    @State private var isLoading = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Logo service
    private let logoService = LogoService()
    
    // Initialize state variables with application data
    init(isPresented: Binding<Bool>, application: Application, onSave: @escaping () -> Void) {
        self._isPresented = isPresented
        self.application = application
        self.onSave = onSave
        
        // Initialize state with existing application data
        self._companyName = State(initialValue: application.companyName)
        self._roleName = State(initialValue: application.roleName)
        self._selectedStatus = State(initialValue: application.status)
        self._dateApplied = State(initialValue: application.dateApplied)
        self._jobListingURL = State(initialValue: application.jobListingURL ?? "")
        
        // Initialize logo if available
        if let logoURL = application.companyLogoURL, let domain = application.companyDomain {
            self._selectedLogo = State(initialValue: LogoSearchResult(
                name: application.companyName,
                domain: domain
            ))
        } else {
            self._selectedLogo = State(initialValue: nil)
        }
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Company Information")) {
                    // Company name with auto logo search
                    VStack(alignment: .leading, spacing: 5) {
                        TextField("Company Name", text: $companyName)
                            .onChange(of: companyName) { newValue in
                                // Only trigger search if not currently selecting a logo
                                if !selectionInProgress {
                                    // Cancel any existing timers
                                    logoSearchTimer?.invalidate()
                                    autoSelectTimer?.invalidate()
                                    
                                    // Clear logo if field is emptied
                                    if newValue.isEmpty {
                                        selectedLogo = nil
                                        showLogoSearch = false
                                        logoSearchResults = []
                                    } else {
                                        // Auto-search with debounce
                                        logoSearchTimer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: false) { _ in
                                            searchLogo()
                                        }
                                    }
                                }
                            }
                        
                        if isSearchingLogo {
                            HStack {
                                Spacer()
                                ProgressView("Searching logos...")
                                    .font(.caption)
                                Spacer()
                            }
                            .padding(.vertical, 5)
                        } else if let logo = selectedLogo {
                            // Selected logo display
                            HStack {
                                AsyncImage(url: URL(string: logo.logoUrlWithKey(apiKey: logoService.apiKey))) { image in
                                    image
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                } placeholder: {
                                    ProgressView()
                                }
                                .frame(width: 40, height: 40)
                                .clipShape(RoundedRectangle(cornerRadius: 5))
                                
                                VStack(alignment: .leading) {
                                    Text(logo.name)
                                        .font(.subheadline)
                                    Text(logo.domain)
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                                
                                Spacer()
                                
                                Button(action: {
                                    withAnimation {
                                        selectedLogo = nil
                                    }
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.gray)
                                }
                            }
                            .padding(.vertical, 5)
                        }
                        
                        // Logo search results
                        if showLogoSearch, !logoSearchResults.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Selecting a Logo...")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                ForEach(logoSearchResults) { logo in
                                    Button(action: {
                                        // Cancel auto-select timer when manually selecting
                                        autoSelectTimer?.invalidate()
                                        
                                        // Flag that we're in the middle of selection to prevent UI issues
                                        selectionInProgress = true
                                        
                                        // Store selected logo
                                        selectedLogo = logo
                                        
                                        // Delay hiding the results to allow the state to update properly
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                            withAnimation {
                                                showLogoSearch = false
                                                selectionInProgress = false
                                            }
                                        }
                                    }) {
                                        HStack {
                                            AsyncImage(url: URL(string: logo.logoUrlWithKey(apiKey: logoService.apiKey))) { image in
                                                image
                                                    .resizable()
                                                    .aspectRatio(contentMode: .fit)
                                            } placeholder: {
                                                ProgressView()
                                            }
                                            .frame(width: 30, height: 30)
                                            .clipShape(RoundedRectangle(cornerRadius: 5))
                                            
                                            VStack(alignment: .leading) {
                                                Text(logo.name)
                                                    .font(.subheadline)
                                                    .foregroundColor(.primary)
                                                Text(logo.domain)
                                                    .font(.caption)
                                                    .foregroundColor(.gray)
                                            }
                                            
                                            Spacer()
                                        }
                                        .padding(.vertical, 5)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                    
                                    Divider()
                                }
                            }
                            .padding(.vertical, 5)
                        }
                    }
                }
                
                Section(header: Text("Role Information")) {
                    TextField("Role Name", text: $roleName)
                    
                    // Improved status picker with colors
                    Picker("Application Status", selection: $selectedStatus) {
                        ForEach(ApplicationStatus.allCases, id: \.self) { status in
                            HStack {
                                Circle()
                                    .fill(statusColor(status))
                                    .frame(width: 10, height: 10)
                                Text(status.rawValue).tag(status)
                            }
                        }
                    }
                    .pickerStyle(MenuPickerStyle()) // Use Menu style for better interaction
                    
                    DatePicker("Date Applied", selection: $dateApplied, displayedComponents: .date)
                }
                
                Section(header: Text("Additional Information")) {
                    TextField("Job Listing URL (Optional)", text: $jobListingURL)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                    
                    Text("If provided, a link icon will be shown on the application card")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .padding(.top, 5)
                }
            }
            .navigationTitle("Edit Application")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("Cancel") {
                    isPresented = false
                },
                trailing: Button("Save") {
                    updateApplication()
                }
                .disabled(companyName.isEmpty || roleName.isEmpty || isLoading || selectionInProgress)
            )
            .alert(isPresented: $showError) {
                Alert(
                    title: Text("Error"),
                    message: Text(errorMessage),
                    dismissButton: .default(Text("OK"))
                )
            }
            .overlay(
                ZStack {
                    if isLoading {
                        Color.black.opacity(0.3)
                            .edgesIgnoringSafeArea(.all)
                        ProgressView()
                            .scaleEffect(1.5)
                    }
                }
            )
            // Add tap gesture to dismiss search results if tapped outside
            .onTapGesture {
                if showLogoSearch && !selectionInProgress {
                    withAnimation {
                        showLogoSearch = false
                    }
                }
            }
        }
    }
    
    // UPDATED: searchLogo function with auto-selection after 2 seconds of inactivity
    private func searchLogo() {
        guard !companyName.isEmpty else { return }
        
        isSearchingLogo = true
        showLogoSearch = true
        
        // Cancel any previous auto-selection timer
        autoSelectTimer?.invalidate()
        
        Task {
            do {
                let results = try await logoService.searchLogos(query: companyName)
                
                await MainActor.run {
                    logoSearchResults = results
                    isSearchingLogo = false
                    
                    if results.isEmpty {
                        // If no results, create a default logo based on company name
                        let simpleDomain = companyName.lowercased()
                            .replacingOccurrences(of: " ", with: "")
                            .replacingOccurrences(of: ".", with: "")
                            .replacingOccurrences(of: ",", with: "") + ".com"
                        
                        let defaultLogo = LogoSearchResult(
                            name: companyName,
                            domain: simpleDomain
                        )
                        
                        logoSearchResults = [defaultLogo]
                    }
                    
                    // If only one result, select it automatically but don't hide the UI immediately
                    if logoSearchResults.count == 1 {
                        selectedLogo = logoSearchResults.first
                        // Keep the search results visible for a moment to ensure the user sees the selection
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                            withAnimation {
                                showLogoSearch = false
                            }
                        }
                    } else if !logoSearchResults.isEmpty {
                        // Multiple results: set timer to auto-select the first one after 2 seconds of inactivity
                        autoSelectTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { _ in
                            // Only auto-select if user hasn't manually selected a logo
                            if selectedLogo == nil && !logoSearchResults.isEmpty {
                                print("Auto-selecting first logo after inactivity timeout")
                                // Flag that we're in the middle of selection to prevent UI issues
                                selectionInProgress = true
                                
                                // Store selected logo
                                selectedLogo = logoSearchResults.first
                                
                                // Delay hiding the results to allow the state to update properly
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    withAnimation {
                                        showLogoSearch = false
                                        selectionInProgress = false
                                    }
                                }
                            }
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    isSearchingLogo = false
                    showLogoSearch = false
                    errorMessage = "Failed to search logos: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
    }
    
    private func updateApplication() {
        guard let currentUser = auth.user else {
            errorMessage = "You must be logged in to update applications"
            showError = true
            return
        }
        
        isLoading = true
        
        // Create updated application object with the same ID
        let updatedApplication = Application(
            id: application.id,
            companyName: companyName,
            roleName: roleName,
            status: selectedStatus,
            dateApplied: dateApplied,
            jobListingURL: jobListingURL.isEmpty ? nil : jobListingURL,
            companyLogoURL: selectedLogo?.logoUrlWithKey(apiKey: logoService.apiKey),
            companyDomain: selectedLogo?.domain,
            userId: currentUser.uid
        )
        
        // Update in Firestore
        Task {
            do {
                try await applicationService.updateApplication(application: updatedApplication)
                
                // Call the completion handler and dismiss on success
                await MainActor.run {
                    onSave()
                    isLoading = false
                    isPresented = false
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    errorMessage = "Failed to update application: \(error.localizedDescription)"
                    showError = true
                }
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
