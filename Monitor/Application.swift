//
//  Application.swift
//  Monitor
//
//  Created on 5/5/25.
//  Updated to remove Store Documents feature
//

import Foundation

enum ApplicationStatus: String, CaseIterable, Codable {
    case waiting = "Waiting"
    case interview = "Interview"
    case rejected = "Rejected"
    case accepted = "Accepted"
    case offer = "Offer"
    
    var color: String {
        switch self {
        case .waiting: return "lightOrange"
        case .interview: return "lightPurple"
        case .rejected: return "lightRed"
        case .accepted: return "lightGreen"
        case .offer: return "lightBlue"
        }
    }
}

struct Application: Hashable, Codable, Identifiable {
    var id: String
    var companyName: String
    var roleName: String
    var status: ApplicationStatus
    var dateApplied: Date
    var jobListingURL: String?
    var companyLogoURL: String?
    var companyDomain: String?
    
    // For search and filtering
    var userId: String // To associate with the current user
}
