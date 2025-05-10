//
//  DeleteApplicationsView.swift
//  Monitor
//
//  Created on 5/9/25.
//

import SwiftUI
import Firebase

/// A simplified view for deleting applications that avoids EnvironmentObject wrapper issues
struct DeleteApplicationsView: View {
    @EnvironmentObject var applicationService: ApplicationService
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedApplicationIds = Set<String>()
    @State private var isDeleting = false
    @State private var showConfirmation = false
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var deletionCompleted = false
    @State private var deletedCount = 0
    
    // Store Firestore reference directly
    private let db = Firestore.firestore()
    
    var body: some View {
        NavigationView {
            ZStack {
                VStack {
                    if applicationService.applications.isEmpty {
                        emptyStateView
                    } else {
                        applicationsList
                    }
                }
                
                // Overlay for deletion in progress
                if isDeleting {
                    Color.black.opacity(0.5)
                        .edgesIgnoringSafeArea(.all)
                        .overlay(
                            VStack(spacing: 20) {
                                ProgressView()
                                    .scaleEffect(1.5)
                                Text("Deleting \(selectedApplicationIds.count) applications...")
                                    .foregroundColor(.white)
                            }
                        )
                }
                
                // Success overlay
                if deletionCompleted {
                    Color.black.opacity(0.5)
                        .edgesIgnoringSafeArea(.all)
                        .overlay(
                            VStack(spacing: 20) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 60))
                                    .foregroundColor(.green)
                                Text("Successfully deleted \(deletedCount) applications")
                                    .foregroundColor(.white)
                                    .multilineTextAlignment(.center)
                                
                                Button("Done") {
                                    dismiss()
                                }
                                .padding()
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                            }
                            .padding(30)
                            .background(Color.gray.opacity(0.8))
                            .cornerRadius(20)
                        )
                }
            }
            .navigationTitle("Delete Applications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !selectedApplicationIds.isEmpty {
                        Button("Delete (\(selectedApplicationIds.count))") {
                            showConfirmation = true
                        }
                        .foregroundColor(.red)
                    }
                }
            }
            .alert("Confirm Deletion", isPresented: $showConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    deleteApplicationsDirectly()
                }
            } message: {
                Text("Are you sure you want to delete \(selectedApplicationIds.count) applications? This action cannot be undone.")
            }
            .alert("Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .onAppear {
                // Setup listener to ensure real-time updates
                applicationService.setupListener()
            }
        }
    }
    
    // MARK: - View Components
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "tray")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No applications available")
                .font(.headline)
            
            Text("There are no applications to delete")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Go Back") {
                dismiss()
            }
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(10)
            .padding(.top)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var applicationsList: some View {
        List {
            ForEach(applicationService.applications) { application in
                ApplicationDeleteRow(
                    application: application,
                    isSelected: selectedApplicationIds.contains(application.id),
                    onToggle: { isSelected in
                        if isSelected {
                            selectedApplicationIds.insert(application.id)
                        } else {
                            selectedApplicationIds.remove(application.id)
                        }
                    }
                )
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                .listRowBackground(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
                        .padding(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                )
            }
            .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .overlay(
            VStack {
                Spacer()
                
                if !selectedApplicationIds.isEmpty {
                    Button(action: {
                        showConfirmation = true
                    }) {
                        Text("Delete Selected (\(selectedApplicationIds.count))")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red)
                            .cornerRadius(10)
                            .padding()
                            .shadow(radius: 3)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .animation(.spring(), value: selectedApplicationIds.count)
                }
            }
        )
    }
    
    // MARK: - Direct Delete Implementation
    
    /// Directly deletes applications without relying on EnvironmentObject in async context
    private func deleteApplicationsDirectly() {
        guard !selectedApplicationIds.isEmpty else { return }
        
        isDeleting = true
        let idsToDelete = Array(selectedApplicationIds)
        
        // Use a simple Task to handle async operations
        Task {
            do {
                guard let currentUser = Auth.auth().currentUser else {
                    throw NSError(domain: "Auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "User not authenticated"])
                }
                
                // Use Firestore batch directly
                let batch = db.batch()
                var deletedCount = 0
                
                // Process each ID individually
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
                    
                    // Refresh data
                    applicationService.setupListener()
                    
                    // Update UI
                    await MainActor.run {
                        self.deletedCount = deletedCount
                        isDeleting = false
                        selectedApplicationIds.removeAll()
                        deletionCompleted = true
                    }
                } else {
                    await MainActor.run {
                        isDeleting = false
                        errorMessage = "No applications were deleted. Make sure you have permission to delete these items."
                        showError = true
                    }
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    errorMessage = "Error deleting applications: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
    }
}

// MARK: - Application Delete Row

struct ApplicationDeleteRow: View {
    let application: Application
    let isSelected: Bool
    let onToggle: (Bool) -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Checkbox
            Button(action: {
                onToggle(!isSelected)
            }) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? .red : .gray)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(BorderlessButtonStyle())
            
            // Application icon/logo
            Group {
                if let logoUrl = application.companyLogoURL, !logoUrl.isEmpty {
                    AsyncImage(url: URL(string: logoUrl)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } placeholder: {
                        Image(systemName: "building.2")
                            .foregroundColor(.gray)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Image(systemName: "building.2")
                        .font(.system(size: 20))
                        .foregroundColor(.gray)
                        .padding(10)
                        .background(Color.gray.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .frame(width: 40, height: 40)
            
            // Application details
            VStack(alignment: .leading, spacing: 4) {
                Text(application.roleName)
                    .font(.headline)
                
                Text(application.companyName)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                HStack {
                    Text(application.status.rawValue)
                        .font(.caption)
                        .foregroundColor(statusColor(application.status))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(statusColor(application.status).opacity(0.15))
                        .cornerRadius(12)
                    
                    Text(formatDate(application.dateApplied))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle(!isSelected)
        }
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.red.opacity(0.05) : Color.white)
        )
    }
    
    // Helper functions
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
    
    private func statusColor(_ status: ApplicationStatus) -> Color {
        switch status {
        case .waiting: return .orange
        case .interview: return .purple
        case .rejected: return .red
        case .accepted: return .green
        case .offer: return .blue
        }
    }
}
