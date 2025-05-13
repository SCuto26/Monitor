//
//  EditApplicationView.swift
//  Monitor
//
//  Created on 5/6/25.
//

import SwiftUI
import Firebase

struct EditApplicationView: View {
    @EnvironmentObject var auth: MonitorAuth
    @EnvironmentObject var applicationService: ApplicationService
    
    @Binding var isPresented: Bool
    var application: Application
    var onSave: () -> Void
    
    // Form fields
    @State private var companyName = ""
    @State private var roleName = ""
    @State private var selectedStatus: ApplicationStatus = .waiting
    @State private var dateApplied = Date()
    @State private var jobListingURL = ""
    
    // Logo search
    @State private var isSearchingLogo = false
    @State private var logoSearchResults: [LogoSearchResult] = []
    @State private var selectedLogo: LogoSearchResult?
    @State private var showLogoSearch = false
    @State private var logoSearchTimer: Timer?
    @State private var selectionInProgress = false // Added to track selection state
    
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Logo service
    private let logoService = LogoService()
    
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
                                    logoSearchTimer?.invalidate()
                                    // Clear logo if field is emptied
                                    if newValue.isEmpty {
                                        selectedLogo = nil
                                        showLogoSearch = false
                                        logoSearchResults = []
                                    } else {
                                        // Auto-search with longer debounce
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
                                Text("Select a Logo:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                ForEach(logoSearchResults) { logo in
                                    Button(action: {
                                        // Flag that we're in the middle of selection
                                        selectionInProgress = true
                                        
                                        // Store the selected logo
                                        selectedLogo = logo
                                        
                                        // Delay hiding the results to ensure state updates properly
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
                            .background(Color.white) // Ensure background is opaque
                            .zIndex(10) // Keep results above other UI elements
                        }
                    }
                }
                
                Section(header: Text("Role Information")) {
                    TextField("Role Name", text: $roleName)
                    
                    Picker("Application Status", selection: $selectedStatus) {
                        ForEach(ApplicationStatus.allCases, id: \.self) { status in
                            Text(status.rawValue).tag(status)
                        }
                    }
                    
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
                    saveApplication()
                }
                .disabled(companyName.isEmpty || roleName.isEmpty || isLoading || isSaving || selectionInProgress)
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
                    if isLoading || isSaving {
                        Color.black.opacity(0.3)
                            .edgesIgnoringSafeArea(.all)
                        VStack {
                            ProgressView()
                                .scaleEffect(1.5)
                            Text(isLoading ? "Loading..." : "Saving...")
                                .foregroundColor(.white)
                                .padding(.top, 10)
                        }
                    }
                }
            )
            .onAppear {
                // Initialize form with application data
                loadApplicationData()
            }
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
    
    private func loadApplicationData() {
        isLoading = true
        
        // Set form fields from the application
        companyName = application.companyName
        roleName = application.roleName
        selectedStatus = application.status
        dateApplied = application.dateApplied
        jobListingURL = application.jobListingURL ?? ""
        
        // If the application has a logo, load it
        if let logoURL = application.companyLogoURL,
           let domain = application.companyDomain {
            selectedLogo = LogoSearchResult(
                name: application.companyName,
                domain: domain
            )
        }
        
        isLoading = false
    }
    
    private func searchLogo() {
        guard !companyName.isEmpty && !selectionInProgress else { return }
        
        isSearchingLogo = true
        showLogoSearch = true
        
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
                    
                    // If only one result, select it automatically but don't hide immediately
                    if logoSearchResults.count == 1 {
                        selectedLogo = logoSearchResults.first
                        
                        // Delay hiding to ensure the user sees the selection
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                            if !selectionInProgress {
                                withAnimation {
                                    showLogoSearch = false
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
    
    private func saveApplication() {
        guard !companyName.isEmpty, !roleName.isEmpty else {
            errorMessage = "Company name and role name are required"
            showError = true
            return
        }
        
        isSaving = true
        
        // Create updated application object
        let updatedApplication = Application(
            id: application.id,
            companyName: companyName,
            roleName: roleName,
            status: selectedStatus,
            dateApplied: dateApplied,
            jobListingURL: jobListingURL.isEmpty ? nil : jobListingURL,
            companyLogoURL: selectedLogo?.logoUrlWithKey(apiKey: logoService.apiKey),
            companyDomain: selectedLogo?.domain,
            userId: application.userId
        )
        
        // Save to Firestore
        Task {
            do {
                try await applicationService.updateApplication(application: updatedApplication)
                
                await MainActor.run {
                    // Ensure real-time listener is active to reflect changes immediately
                    applicationService.setupListener()
                    
                    isSaving = false
                    
                    // Call completion handler
                    onSave()
                    
                    // Dismiss the sheet
                    isPresented = false
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    errorMessage = "Failed to update application: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
    }
}
