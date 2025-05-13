//
//  ApplicationService.swift
//  Monitor
//
//  Created on 5/5/25.
//  Updated to remove Store Documents feature
//  Updated with simplified search implementation
//

import Foundation
import Firebase

let COLLECTION_NAME = "applications"
let PAGE_LIMIT = 20 // For pagination

enum ApplicationServiceError: Error {
    case mismatchedDocumentError
    case unexpectedError
    case notAuthorized
    case networkError(String)
    case timeoutError
}

class ApplicationService: ObservableObject {
    private let db = Firestore.firestore()
    
    // Published properties for SwiftUI to observe
    @Published var applications: [Application] = []
    @Published var error: Error?
    @Published var isLoading = false
    @Published var hasMoreApplications = true
    
    // For pagination
    private var lastDocument: DocumentSnapshot?
    
    // Current search term
    @Published var searchTerm = ""
    
    // Current filter options (kept for backward compatibility)
    @Published var companyFilter: String?
    @Published var roleFilter: String?
    @Published var statusFilter: ApplicationStatus?
    @Published var sortOrder: SortOrder = .dateDesc
    
    // Sort order enum
    enum SortOrder: String, CaseIterable {
        case dateDesc = "Most Recent"
        case dateAsc = "Oldest First"
        case companyAsc = "Company (A-Z)"
    }
    
    // Listener for real-time updates
    private var listenerRegistration: ListenerRegistration?
    
    deinit {
        // Clean up listener when object is deallocated
        removeListener()
    }
    
    // MARK: - Create Application
    
    func createApplication(application: Application) -> String {
        print("Starting to create application...")
        var ref: DocumentReference? = nil
        
        ref = db.collection(COLLECTION_NAME).addDocument(data: [
            "companyName": application.companyName,
            "roleName": application.roleName,
            "status": application.status.rawValue,
            "dateApplied": application.dateApplied,
            "userId": application.userId,
            "jobListingURL": application.jobListingURL ?? "",
            "companyLogoURL": application.companyLogoURL ?? "",
            "companyDomain": application.companyDomain ?? ""
        ]) { [weak self] possibleError in
            if let actualError = possibleError {
                print("Error creating application: \(actualError.localizedDescription)")
                DispatchQueue.main.async {
                    self?.error = actualError
                }
            } else {
                print("Application created successfully with ID: \(ref?.documentID ?? "unknown")")
                // Setup listener again to ensure the new application appears
                DispatchQueue.main.async {
                    // Only restart the listener if we don't have a complex filter active
                    if self?.companyFilter == nil && self?.roleFilter == nil && self?.statusFilter == nil {
                        self?.setupListener()
                    }
                    
                    // Post notification that an application was created
                    NotificationCenter.default.post(name: NSNotification.Name("ApplicationCreated"), object: nil)
                }
            }
        }
        
        return ref?.documentID ?? ""
    }
    
    // MARK: - Update Application
    
    func updateApplication(application: Application) async throws {
        print("Starting application update process for ID: \(application.id)")
        
        do {
            // Verify user owns the application
            let document = try await db.collection(COLLECTION_NAME).document(application.id).getDocument()
            
            guard let data = document.data(),
                  let userId = data["userId"] as? String else {
                print("Document data missing or invalid")
                throw ApplicationServiceError.mismatchedDocumentError
            }
            
            // Check if current user is the author
            guard let currentUser = Auth.auth().currentUser,
                  currentUser.uid == userId else {
                print("Current user is not the owner of this application record")
                throw ApplicationServiceError.notAuthorized
            }
            
            // Update the application
            try await db.collection(COLLECTION_NAME).document(application.id).updateData([
                "companyName": application.companyName,
                "roleName": application.roleName,
                "status": application.status.rawValue,
                "dateApplied": application.dateApplied,
                "jobListingURL": application.jobListingURL ?? "",
                "companyLogoURL": application.companyLogoURL ?? "",
                "companyDomain": application.companyDomain ?? ""
            ])
            
            print("Application updated successfully")
            
            // The snapshot listener will automatically update the UI
            // Post notification that an application was updated
            await MainActor.run {
                NotificationCenter.default.post(name: NSNotification.Name("ApplicationUpdated"), object: nil)
            }
        } catch {
            print("Error updating application: \(error.localizedDescription)")
            throw error
        }
    }
    
    // MARK: - Update Application Status

    func updateApplicationStatus(applicationId: String, newStatus: ApplicationStatus) async throws {
        print("Updating status for application ID: \(applicationId) to \(newStatus.rawValue)")
        
        do {
            // Verify user owns the application
            let document = try await db.collection(COLLECTION_NAME).document(applicationId).getDocument()
            
            guard let data = document.data(),
                  let userId = data["userId"] as? String else {
                print("Document data missing or invalid")
                throw ApplicationServiceError.mismatchedDocumentError
            }
            
            // Check if current user is the owner
            guard let currentUser = Auth.auth().currentUser,
                  currentUser.uid == userId else {
                print("Current user is not the owner of this application record")
                throw ApplicationServiceError.notAuthorized
            }
            
            // Update just the status
            try await db.collection(COLLECTION_NAME).document(applicationId).updateData([
                "status": newStatus.rawValue
            ])
            
            print("Application status updated successfully")
            
            // The snapshot listener will update the UI automatically
            // But also update the local array for immediate feedback in case of network delays
            await MainActor.run {
                if let index = self.applications.firstIndex(where: { $0.id == applicationId }) {
                    self.applications[index].status = newStatus
                }
                
                // Post notification that an application status was updated
                NotificationCenter.default.post(name: NSNotification.Name("ApplicationUpdated"), object: nil)
            }
        } catch {
            print("Error updating application status: \(error.localizedDescription)")
            if let nsError = error as NSError? {
                print("Error domain: \(nsError.domain), code: \(nsError.code)")
                print("Error details: \(nsError.userInfo)")
                
                // Check for missing index error
                if nsError.domain == "FIRFirestoreErrorDomain" && nsError.code == 9 {
                    if let indexURL = nsError.userInfo["NSLocalizedFailureReasonErrorKey"] as? String {
                        print("⚠️ MISSING INDEX ERROR - Create the index at: \(indexURL)")
                    }
                }
            }
            throw error
        }
    }
    
    // MARK: - Delete Application

    func deleteApplication(applicationId: String) async throws {
        print("Starting application deletion process for ID: \(applicationId)")
        
        do {
            // Verify user owns the application
            let document = try await db.collection(COLLECTION_NAME).document(applicationId).getDocument()
            
            guard let data = document.data(),
                  let userId = data["userId"] as? String else {
                print("Document data missing or invalid")
                throw ApplicationServiceError.mismatchedDocumentError
            }
            
            // Check if current user is the owner
            guard let currentUser = Auth.auth().currentUser,
                  currentUser.uid == userId else {
                print("Current user is not the owner of this application record")
                throw ApplicationServiceError.notAuthorized
            }
            
            print("Verification passed, deleting application...")
            
            // Delete the application
            try await db.collection(COLLECTION_NAME).document(applicationId).delete()
            
            print("Application deleted successfully from Firestore")
            
            // Even though the snapshot listener should update the UI automatically,
            // also manually update the applications array to ensure immediate UI feedback
            await MainActor.run {
                print("Manually updating applications array after deletion")
                self.applications.removeAll { $0.id == applicationId }
                
                // Post notification that an application was deleted
                NotificationCenter.default.post(name: NSNotification.Name("ApplicationDeleted"), object: nil)
            }
        } catch {
            print("Error deleting application: \(error.localizedDescription)")
            if let nsError = error as NSError? {
                print("Error domain: \(nsError.domain), code: \(nsError.code)")
                print("Error details: \(nsError.userInfo)")
            }
            throw error
        }
    }
    
    // MARK: - Real-time Listener
    
    func setupListener() {
        print("Setting up real-time listener for applications...")
        
        // Remove any existing listener
        removeListener()
        
        guard let currentUser = Auth.auth().currentUser else {
            print("No user logged in")
            return
        }
        
        DispatchQueue.main.async { [weak self] in
            self?.isLoading = true
        }
        
        // SIMPLIFIED QUERY FOR INITIAL IMPLEMENTATION
        // Start with a simple query that just filters by userId and sorts by date
        // This avoids composite index requirements initially
        
        var query: Query = db.collection(COLLECTION_NAME)
            .whereField("userId", isEqualTo: currentUser.uid)
        
        // Apply sort order - this will require one simple composite index
        switch sortOrder {
        case .dateDesc:
            query = query.order(by: "dateApplied", descending: true)
        case .dateAsc:
            query = query.order(by: "dateApplied", descending: false)
        case .companyAsc:
            query = query.order(by: "companyName", descending: false)
        }
        
        // Only apply additional filters if they're set
        // Apply these filters conditionally to reduce the need for many composite indexes
        if let statusFilter = statusFilter {
            print("Applying status filter: \(statusFilter.rawValue)")
            query = query.whereField("status", isEqualTo: statusFilter.rawValue)
        }
        
        if let companyFilter = companyFilter, !companyFilter.isEmpty {
            print("Applying company filter: \(companyFilter)")
            query = query.whereField("companyName", isEqualTo: companyFilter)
        }
        
        if let roleFilter = roleFilter, !roleFilter.isEmpty {
            print("Applying role filter: \(roleFilter)")
            query = query.whereField("roleName", isEqualTo: roleFilter)
        }
        
        // Limit results for pagination
        query = query.limit(to: PAGE_LIMIT)
        
        // Setup listener with more verbose debug logging
        print("Registering snapshot listener with query: \(query)")
        listenerRegistration = query.addSnapshotListener { [weak self] (querySnapshot, error) in
            guard let self = self else { return }
            
            if let error = error {
                print("Error setting up listener: \(error.localizedDescription)")
                if let firestoreError = error as NSError? {
                    print("Firestore error domain: \(firestoreError.domain)")
                    print("Firestore error code: \(firestoreError.code)")
                    print("Firestore error details: \(firestoreError.userInfo)")
                    
                    // Check for missing index error
                    if firestoreError.domain == "FIRFirestoreErrorDomain" && firestoreError.code == 9 {
                        if let indexURL = firestoreError.userInfo["NSLocalizedFailureReasonErrorKey"] as? String {
                            print("⚠️ MISSING INDEX ERROR - Create the index at: \(indexURL)")
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    self.error = error
                    self.isLoading = false
                }
                return
            }
            
            guard let snapshot = querySnapshot else {
                print("No snapshot received")
                DispatchQueue.main.async {
                    self.isLoading = false
                }
                return
            }
            
            print("Received snapshot with \(snapshot.documents.count) documents")
            
            do {
                // Parse applications
                let parsedApplications = try snapshot.documents.map {
                    let data = $0.data()
                    
                    // Extract field values
                    guard let companyName = data["companyName"] as? String,
                          let roleName = data["roleName"] as? String,
                          let statusRaw = data["status"] as? String,
                          let dateAsTimestamp = data["dateApplied"] as? Timestamp,
                          let userId = data["userId"] as? String else {
                        print("Error parsing document \($0.documentID): Missing required fields")
                        throw ApplicationServiceError.mismatchedDocumentError
                    }
                    
                    // Convert status string to enum
                    guard let status = ApplicationStatus(rawValue: statusRaw) else {
                        print("Invalid status value: \(statusRaw)")
                        throw ApplicationServiceError.mismatchedDocumentError
                    }
                    
                    // Get optional fields
                    let jobListingURL = data["jobListingURL"] as? String
                    let companyLogoURL = data["companyLogoURL"] as? String
                    let companyDomain = data["companyDomain"] as? String
                    
                    return Application(
                        id: $0.documentID,
                        companyName: companyName,
                        roleName: roleName,
                        status: status,
                        dateApplied: dateAsTimestamp.dateValue(),
                        jobListingURL: jobListingURL,
                        companyLogoURL: companyLogoURL,
                        companyDomain: companyDomain,
                        userId: userId
                    )
                }
                
                // Update UI on main thread
                DispatchQueue.main.async {
                    // Update applications array with new data
                    self.applications = parsedApplications
                    
                    // Update lastDocument for pagination
                    self.lastDocument = snapshot.documents.last
                    
                    // Check if we have more applications
                    self.hasMoreApplications = snapshot.documents.count >= PAGE_LIMIT
                    
                    // Update loading state
                    self.isLoading = false
                    
                    // Post notification that applications were loaded
                    // This helps with keeping the count updated
                    NotificationCenter.default.post(name: NSNotification.Name("ApplicationsLoaded"), object: nil, userInfo: ["count": parsedApplications.count])
                }
                
            } catch {
                print("Error parsing documents: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.error = error
                    self.isLoading = false
                }
            }
        }
    }
    
    func removeListener() {
        if let listener = listenerRegistration {
            print("Removing real-time listener")
            listener.remove()
            listenerRegistration = nil
        }
    }
    
    // MARK: - Fetch Applications with Pagination
    
    func fetchMoreApplications() async throws {
        print("Fetching more applications...")
        
        guard hasMoreApplications, let lastDocument = self.lastDocument else {
            print("No more applications to fetch or no last document reference")
            return
        }
        
        guard let currentUser = Auth.auth().currentUser else {
            print("No user logged in")
            return
        }
        
        DispatchQueue.main.async { [weak self] in
            self?.isLoading = true
        }
        
        do {
            // Create query based on filters
            var query: Query = db.collection(COLLECTION_NAME)
                .whereField("userId", isEqualTo: currentUser.uid)
            
            // Apply sort order
            switch sortOrder {
            case .dateDesc:
                query = query.order(by: "dateApplied", descending: true)
            case .dateAsc:
                query = query.order(by: "dateApplied", descending: false)
            case .companyAsc:
                query = query.order(by: "companyName", descending: false)
            }
            
            // Only apply additional filters if they're set
            if let statusFilter = statusFilter {
                query = query.whereField("status", isEqualTo: statusFilter.rawValue)
            }
            
            if let companyFilter = companyFilter, !companyFilter.isEmpty {
                query = query.whereField("companyName", isEqualTo: companyFilter)
            }
            
            if let roleFilter = roleFilter, !roleFilter.isEmpty {
                query = query.whereField("roleName", isEqualTo: roleFilter)
            }
            
            // Start after the last document
            query = query.start(afterDocument: lastDocument)
            
            // Limit results for pagination
            query = query.limit(to: PAGE_LIMIT)
            
            let querySnapshot = try await query.getDocuments()
            
            // Update last document for pagination
            self.lastDocument = querySnapshot.documents.last
            
            // Check if we have more applications
            DispatchQueue.main.async { [weak self] in
                self?.hasMoreApplications = querySnapshot.documents.count >= PAGE_LIMIT
            }
            
            // Parse applications
            let newApplications = try querySnapshot.documents.map {
                let data = $0.data()
                
                // Extract field values
                guard let companyName = data["companyName"] as? String,
                      let roleName = data["roleName"] as? String,
                      let statusRaw = data["status"] as? String,
                      let dateAsTimestamp = data["dateApplied"] as? Timestamp,
                      let userId = data["userId"] as? String else {
                    print("Error parsing document \($0.documentID): Missing required fields")
                    throw ApplicationServiceError.mismatchedDocumentError
                }
                
                // Convert status string to enum
                guard let status = ApplicationStatus(rawValue: statusRaw) else {
                    print("Invalid status value: \(statusRaw)")
                    throw ApplicationServiceError.mismatchedDocumentError
                }
                
                // Get optional fields
                let jobListingURL = data["jobListingURL"] as? String
                let companyLogoURL = data["companyLogoURL"] as? String
                let companyDomain = data["companyDomain"] as? String
                
                return Application(
                    id: $0.documentID,
                    companyName: companyName,
                    roleName: roleName,
                    status: status,
                    dateApplied: dateAsTimestamp.dateValue(),
                    jobListingURL: jobListingURL,
                    companyLogoURL: companyLogoURL,
                    companyDomain: companyDomain,
                    userId: userId
                )
            }
            
            // Update UI on main thread
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.applications.append(contentsOf: newApplications)
                self.isLoading = false
                
                // Post notification that more applications were loaded
                NotificationCenter.default.post(name: NSNotification.Name("ApplicationsLoaded"), object: nil)
            }
            
        } catch {
            print("Error fetching more applications: \(error.localizedDescription)")
            if let nsError = error as NSError? {
                print("Error domain: \(nsError.domain), code: \(nsError.code)")
                print("Error details: \(nsError.userInfo)")
                
                // Check for missing index error
                if nsError.domain == "FIRFirestoreErrorDomain" && nsError.code == 9 {
                    if let indexURL = nsError.userInfo["NSLocalizedFailureReasonErrorKey"] as? String {
                        print("⚠️ MISSING INDEX ERROR - Create the index at: \(indexURL)")
                    }
                }
            }
            
            DispatchQueue.main.async { [weak self] in
                self?.isLoading = false
                self?.error = error
            }
            throw error
        }
    }
    
    // MARK: - Search Applications
    
    // IMPROVED: Simplified search implementation that searches across multiple fields
    func searchApplications(query: String) {
        guard !query.isEmpty else {
            // If query is empty, reset search and show all applications
            resetFilters()
            return
        }
        
        print("Searching applications with query: \(query)")
        searchTerm = query.lowercased()
        
        guard let currentUser = Auth.auth().currentUser else {
            print("No user logged in")
            return
        }
        
        // Remove existing listener
        removeListener()
        
        DispatchQueue.main.async { [weak self] in
            self?.isLoading = true
        }
        
        // We'll search locally with Firestore to look across multiple fields
        let firestoreQuery = db.collection(COLLECTION_NAME)
            .whereField("userId", isEqualTo: currentUser.uid)
            .order(by: "dateApplied", descending: true)
            .limit(to: 100) // Limit to avoid loading too much data
        
        firestoreQuery.getDocuments { [weak self] (snapshot, error) in
            guard let self = self else { return }
            
            if let error = error {
                print("Error searching applications: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.error = error
                    self.isLoading = false
                }
                return
            }
            
            guard let documents = snapshot?.documents else {
                print("No documents found")
                DispatchQueue.main.async {
                    self.applications = []
                    self.isLoading = false
                }
                return
            }
            
            do {
                // Parse all applications
                let allApplications = try documents.map {
                    let data = $0.data()
                    
                    // Extract field values
                    guard let companyName = data["companyName"] as? String,
                          let roleName = data["roleName"] as? String,
                          let statusRaw = data["status"] as? String,
                          let dateAsTimestamp = data["dateApplied"] as? Timestamp,
                          let userId = data["userId"] as? String else {
                        print("Error parsing document \($0.documentID): Missing required fields")
                        throw ApplicationServiceError.mismatchedDocumentError
                    }
                    
                    // Convert status string to enum
                    guard let status = ApplicationStatus(rawValue: statusRaw) else {
                        print("Invalid status value: \(statusRaw)")
                        throw ApplicationServiceError.mismatchedDocumentError
                    }
                    
                    // Get optional fields
                    let jobListingURL = data["jobListingURL"] as? String
                    let companyLogoURL = data["companyLogoURL"] as? String
                    let companyDomain = data["companyDomain"] as? String
                    
                    return Application(
                        id: $0.documentID,
                        companyName: companyName,
                        roleName: roleName,
                        status: status,
                        dateApplied: dateAsTimestamp.dateValue(),
                        jobListingURL: jobListingURL,
                        companyLogoURL: companyLogoURL,
                        companyDomain: companyDomain,
                        userId: userId
                    )
                }
                
                // Filter applications by search term - case insensitive
                let searchTermLower = self.searchTerm.lowercased()
                let filteredApplications = allApplications.filter { application in
                    // Search in company name, role name, and status
                    application.companyName.lowercased().contains(searchTermLower) ||
                    application.roleName.lowercased().contains(searchTermLower) ||
                    application.status.rawValue.lowercased().contains(searchTermLower)
                }
                
                print("Found \(filteredApplications.count) matching applications")
                
                // Update UI on main thread
                DispatchQueue.main.async {
                    self.applications = filteredApplications
                    self.isLoading = false
                    
                    // Post notification about search results
                    NotificationCenter.default.post(
                        name: NSNotification.Name("ApplicationsLoaded"),
                        object: nil,
                        userInfo: ["count": filteredApplications.count]
                    )
                }
                
            } catch {
                print("Error parsing documents: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.error = error
                    self.isLoading = false
                }
            }
        }
    }
    
    // MARK: - Reset Filters
    
    // Simplified reset filters
    func resetFilters() {
        print("Resetting all filters")
        companyFilter = nil
        roleFilter = nil
        statusFilter = nil
        searchTerm = ""
        
        // Reset and restart listener
        setupListener()
    }
    
    // MARK: - Count Applications
    
    func countApplications() async -> Int {
        guard let currentUser = Auth.auth().currentUser else {
            return 0
        }
        
        do {
            let snapshot = try await db.collection(COLLECTION_NAME)
                .whereField("userId", isEqualTo: currentUser.uid)
                .count
                .getAggregation(source: .server)
            
            let count = Int(truncating: snapshot.count)
            
            // Post notification with the current count
            await MainActor.run {
                NotificationCenter.default.post(
                    name: NSNotification.Name("ApplicationCountUpdated"),
                    object: nil,
                    userInfo: ["count": count]
                )
            }
            
            return count
        } catch {
            print("Error counting applications: \(error.localizedDescription)")
            return applications.count // Fallback to local count
        }
    }
    
    
    // MARK: - Batch Delete Applications

    /// Efficiently deletes multiple applications at once using a Firestore batch
    /// - Parameter applicationIds: Array of application IDs to delete
    func batchDeleteApplications(applicationIds: [String]) async throws {
        guard !applicationIds.isEmpty else { return }
        print("Starting batch deletion of \(applicationIds.count) applications")
        
        // Ensure the user is authorized
        guard let currentUser = Auth.auth().currentUser else {
            print("No user logged in")
            throw ApplicationServiceError.notAuthorized
        }
        
        // Create a batch
        let batch = db.batch()
        var attemptedIds = [String]()
        
        // First verify ownership for all documents
        for applicationId in applicationIds {
            do {
                let document = try await db.collection(COLLECTION_NAME).document(applicationId).getDocument()
                
                guard let data = document.data(),
                      let userId = data["userId"] as? String else {
                    print("Document data missing or invalid for ID: \(applicationId)")
                    continue
                }
                
                // Check if current user is the owner
                if currentUser.uid == userId {
                    // Add to batch if authorized
                    let docRef = db.collection(COLLECTION_NAME).document(applicationId)
                    batch.deleteDocument(docRef)
                    attemptedIds.append(applicationId)
                } else {
                    print("User is not authorized to delete application: \(applicationId)")
                }
            } catch {
                print("Error checking document \(applicationId): \(error.localizedDescription)")
            }
        }
        
        // Commit the batch if there are operations to perform
        if !attemptedIds.isEmpty {
            do {
                try await batch.commit()
                print("Successfully batch deleted \(attemptedIds.count) applications")
                
                // Update UI on main thread
                await MainActor.run {
                    // Remove deleted applications from the local array
                    applications.removeAll { app in
                        attemptedIds.contains(app.id)
                    }
                    
                    // Post notification that applications were deleted
                    NotificationCenter.default.post(
                        name: NSNotification.Name("ApplicationsDeleted"),
                        object: nil,
                        userInfo: ["count": attemptedIds.count]
                    )
                }
            } catch {
                print("Error committing batch deletion: \(error.localizedDescription)")
                throw error
            }
        } else {
            print("No applications were included in the batch - nothing to delete")
        }
    }
}
