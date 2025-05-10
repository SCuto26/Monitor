//
//  ApplicationService+BatchDelete.swift
//  Monitor
//
//  Created on 5/9/25.
//

import Foundation
import Firebase

// MARK: - Batch Delete Extension

extension ApplicationService {
    
    /// Efficiently deletes multiple applications using a Firestore batch operation
    /// - Parameter applicationIds: Array of application IDs to delete
    /// - Returns: Number of successfully deleted applications
    func batchDeleteApplications(applicationIds: [String]) async throws -> Int {
        guard !applicationIds.isEmpty else { return 0 }
        print("Starting batch deletion for \(applicationIds.count) applications")
        
        // Ensure the user is authorized
        guard let currentUser = Auth.auth().currentUser else {
            print("No user logged in")
            throw ApplicationServiceError.notAuthorized
        }
        
        // Start a batch
        let firestore = Firestore.firestore()
        let batch = firestore.batch()
        var deletedCount = 0
        
        // First, verify ownership for all applications
        for applicationId in applicationIds {
            do {
                let docRef = firestore.collection(COLLECTION_NAME).document(applicationId)
                let document = try await docRef.getDocument()
                
                guard let data = document.data(),
                      let userId = data["userId"] as? String else {
                    print("Document data missing or invalid for ID: \(applicationId)")
                    continue
                }
                
                // Only delete if current user is the owner
                if currentUser.uid == userId {
                    batch.deleteDocument(docRef)
                    deletedCount += 1
                    print("Added application \(applicationId) to batch deletion")
                } else {
                    print("User not authorized to delete application: \(applicationId)")
                }
            } catch {
                print("Error verifying ownership of \(applicationId): \(error.localizedDescription)")
            }
        }
        
        if deletedCount > 0 {
            do {
                try await batch.commit()
                print("Successfully batch deleted \(deletedCount) applications")
                
                // Update the UI on main thread
                await MainActor.run {
                    // Trigger a refresh of the applications list
                    // The real-time listener will handle this, but we also update our local array
                    // to ensure immediate feedback even if there are network delays
                    applications.removeAll { app in
                        applicationIds.contains(app.id)
                    }
                    
                    // Post notification for application count updates
                    NotificationCenter.default.post(
                        name: NSNotification.Name("ApplicationsDeleted"),
                        object: nil,
                        userInfo: ["count": deletedCount]
                    )
                }
                
                return deletedCount
            } catch {
                print("Error committing batch deletion: \(error.localizedDescription)")
                throw error
            }
        } else {
            print("No applications to delete in batch")
            return 0
        }
    }
}
