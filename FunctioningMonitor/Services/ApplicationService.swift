//
//  ApplicationService.swift
//  Monitor
//
//  Created on 5/5/25.
//

import Foundation
import Firebase

let COLLECTION_NAME = "applications"
let DOCUMENTS_COLLECTION = "user_documents"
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
    
    // Current filter options --> only one can be active at a time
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
            
            // Update the applications array if this application is in it
            await MainActor.run {
                if let index = self.applications.firstIndex(where: { $0.id == application.id }) {
                    self.applications[index] = application
                }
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
            
            // Update the applications array if this application is in it
            await MainActor.run {
                if let index = self.applications.firstIndex(where: { $0.id == applicationId }) {
                    self.applications[index].status = newStatus
                }
            }
        } catch {
            print("Error updating application status: \(error.localizedDescription)")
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
            
            // Delete the application
            try await db.collection(COLLECTION_NAME).document(applicationId).delete()
            
            print("Application deleted successfully")
            
            // Update the local applications array
            await MainActor.run {
                self.applications.removeAll { $0.id == applicationId }
            }
            
        } catch {
            print("Error deleting application: \(error.localizedDescription)")
            throw error
        }
    }
    
    // MARK: - Real-time Listener
    
    func setupListener() {
        print("Setting up real-time listener for applications...")
        print("Current filters - Company: \(companyFilter ?? "None"), Role: \(roleFilter ?? "None"), Status: \(statusFilter?.rawValue ?? "None")")
        
        // Remove any existing listener
        removeListener()
        
        guard let currentUser = Auth.auth().currentUser else {
            print("No user logged in")
            return
        }
        
        DispatchQueue.main.async { [weak self] in
            self?.isLoading = true
        }
        
        // Create query based on filters - only one filter is applied at a time
        var query: Query = db.collection(COLLECTION_NAME)
            .whereField("userId", isEqualTo: currentUser.uid)
        
        // Apply status filter if set (status is the only exact-match filter we support at the database level)
        if let statusFilter = statusFilter {
            print("Applying status filter: \(statusFilter.rawValue)")
            query = query.whereField("status", isEqualTo: statusFilter.rawValue)
        }
        
        // Apply sort order
        switch sortOrder {
        case .dateDesc:
            query = query.order(by: "dateApplied", descending: true)
        case .dateAsc:
            query = query.order(by: "dateApplied", descending: false)
        case .companyAsc:
            query = query.order(by: "companyName", descending: false)
        }
        
        // Limit results for pagination
        query = query.limit(to: PAGE_LIMIT)
        
        // Setup listener
        listenerRegistration = query.addSnapshotListener { [weak self] (querySnapshot, error) in
            guard let self = self else { return }
            
            if let error = error {
                print("Error setting up listener: \(error.localizedDescription)")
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
                    
                    // Convert status string to enum with backward compatibility for "Waiting"/"Applied"
                    var status: ApplicationStatus
                    if let validStatus = ApplicationStatus(rawValue: statusRaw) {
                        status = validStatus
                    } else if statusRaw == "Waiting" {
                        // Handle legacy "Waiting" values that are now "Applied"
                        status = .waiting // This enum now has "Applied" as its rawValue
                    } else {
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
                
                // Filter results client-side for partial matches
                var filteredApplications = parsedApplications
                
                // If company filter is set, apply contains filter client-side
                if let companyFilter = self.companyFilter, !companyFilter.isEmpty {
                    print("Applying client-side company filter: \(companyFilter)")
                    filteredApplications = filteredApplications.filter { application in
                        application.companyName.lowercased().contains(companyFilter.lowercased())
                    }
                }
                
                // If role filter is set, apply contains filter client-side
                if let roleFilter = self.roleFilter, !roleFilter.isEmpty {
                    print("Applying client-side role filter: \(roleFilter)")
                    filteredApplications = filteredApplications.filter { application in
                        application.roleName.lowercased().contains(roleFilter.lowercased())
                    }
                }
                
                // Update UI on main thread
                DispatchQueue.main.async {
                    // Update applications array with new data
                    self.applications = filteredApplications
                    
                    // Update lastDocument for pagination
                    self.lastDocument = snapshot.documents.last
                    
                    // Check if we have more applications
                    self.hasMoreApplications = snapshot.documents.count >= PAGE_LIMIT
                    
                    // Update loading state
                    self.isLoading = false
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
            // Create query based on filters - only apply one filter at a time
            var query: Query = db.collection(COLLECTION_NAME)
                .whereField("userId", isEqualTo: currentUser.uid)
            
            // Apply status filter if set (status is the only exact-match filter we support at the database level)
            if let statusFilter = statusFilter {
                query = query.whereField("status", isEqualTo: statusFilter.rawValue)
            }
            
            // Apply sort order
            switch sortOrder {
            case .dateDesc:
                query = query.order(by: "dateApplied", descending: true)
            case .dateAsc:
                query = query.order(by: "dateApplied", descending: false)
            case .companyAsc:
                query = query.order(by: "companyName", descending: false)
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
                
                // Convert status string to enum with backward compatibility
                var status: ApplicationStatus
                if let validStatus = ApplicationStatus(rawValue: statusRaw) {
                    status = validStatus
                } else if statusRaw == "Waiting" {
                    // Handle legacy "Waiting" values that are now "Applied"
                    status = .waiting // This now has rawValue "Applied"
                } else {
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
            
            // Filter results client-side for partial matches
            var filteredApplications = newApplications
                
            // If company filter is set, apply contains filter client-side
            if let companyFilter = companyFilter, !companyFilter.isEmpty {
                filteredApplications = filteredApplications.filter { application in
                    application.companyName.lowercased().contains(companyFilter.lowercased())
                }
            }
            
            // If role filter is set, apply contains filter client-side
            if let roleFilter = roleFilter, !roleFilter.isEmpty {
                filteredApplications = filteredApplications.filter { application in
                    application.roleName.lowercased().contains(roleFilter.lowercased())
                }
            }
            
            // Update UI on main thread
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.applications.append(contentsOf: filteredApplications)
                self.isLoading = false
            }
            
        } catch {
            print("Error fetching more applications: \(error.localizedDescription)")
            DispatchQueue.main.async { [weak self] in
                self?.isLoading = false
                self?.error = error
            }
            throw error
        }
    }
    
    // MARK: - Search Applications
    
    func searchApplications(query: String) {
        guard !query.isEmpty else {
            // If query is empty, reset search and show all applications
            resetFilters()
            return
        }
        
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
        
        // Search locally instead of with Firestore query because it's needed to search across multiple fields
        let query = db.collection(COLLECTION_NAME)
            .whereField("userId", isEqualTo: currentUser.uid)
            .limit(to: 100) // Limit to avoid loading too much data
        
        query.getDocuments { [weak self] (snapshot, error) in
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
                    
                    // Convert status string to enum with backward compatibility
                    var status: ApplicationStatus
                    if let validStatus = ApplicationStatus(rawValue: statusRaw) {
                        status = validStatus
                    } else if statusRaw == "Waiting" {
                        // Handle legacy "Waiting" values that are now "Applied"
                        status = .waiting // This now has rawValue "Applied"
                    } else {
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
                
                // Filter applications locally based on search term
                let searchTermLower = self.searchTerm.lowercased()
                let filteredApplications = allApplications.filter { application in
                    application.companyName.lowercased().contains(searchTermLower) ||
                    application.roleName.lowercased().contains(searchTermLower)
                }
                
                // Update UI on main thread
                DispatchQueue.main.async {
                    self.applications = filteredApplications
                    self.isLoading = false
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
            
            return Int(truncating: snapshot.count)
        } catch {
            print("Error counting applications: \(error.localizedDescription)")
            return applications.count // Fallback to local count
        }
    }
}
