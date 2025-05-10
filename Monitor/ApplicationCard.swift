//
//  ApplicationCard.swift
//  Monitor
//
//  Updated on 5/9/25 to align dropdown to right edge and drop below
//

import SwiftUI

struct ApplicationCard: View {
    @EnvironmentObject var applicationService: ApplicationService
    @Environment(\.openURL) private var openURL  // Environment openURL
    
    var application: Application
    
    @State private var showStatusOptions = false
    @State private var isUpdating = false
    @State private var showJobConfirmation = false
    @State private var showAnimation = false
    @State private var targetStatus: ApplicationStatus? = nil
    @State private var showDeleteConfirmation = false
    
    // Added state for URL confirmation
    @State private var showUrlConfirmation = false
    @State private var urlToOpen: URL? = nil
    
    // Ripple animation properties
    @State private var showRipple = false
    @State private var cardSize: CGSize = .zero
    
    // Animation durations - adjusted for better seamless transitions
    private let rippleDuration: Double = 1.2
    private let rippleFadeAfter: Double = 0.3
    private let pillExpandDuration: Double = 0.35
    private let pillContractDuration: Double = 0.6
    
    var body: some View {
        mainCardView
            .overlay(
                Group {
                    if isUpdating {
                        Color.black.opacity(0.2)
                            .cornerRadius(12)
                            .overlay(
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            )
                    }
                }
            )
            .alert(isPresented: $showDeleteConfirmation) {
                deleteConfirmationAlert
            }
            .confirmationDialog(
                "Open Job Listing",
                isPresented: $showUrlConfirmation,
                titleVisibility: .visible
            ) {
                if let url = urlToOpen {
                    Button("Open in Browser") {
                        openURL(url)
                    }
                    
                    Button("Copy URL", role: .none) {
                        UIPasteboard.general.string = url.absoluteString
                    }
                }
                
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Would you like to open the job listing URL?")
            }
            .onChange(of: application.status) { newStatus in
                handleStatusChange(newStatus)
            }
    }
    
    // MARK: - View Components
    
    private var mainCardView: some View {
        VStack {
            ZStack {
                // Card background
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)
                
                // Ripple effect (conditionally shown)
                rippleEffectView
                
                // Card content
                cardContentView
            }
            .background(
                GeometryReader { geo in
                    Color.clear.onAppear {
                        // Store card size for ripple positioning
                        cardSize = geo.size
                    }
                }
            )
            
            // Status options dropdown - DROPS BELOW CARD
            if showStatusOptions {
                statusOptionsView
                    .frame(width: 130) // Fixed width for dropdown
                    .offset(x: 100) // Offset to right - same as before
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(100) // Ensure it appears above everything
            }
        }
        .background(Color.white.cornerRadius(12))
    }
    
    private var rippleEffectView: some View {
        Group {
            if showRipple, let status = targetStatus {
                MaterialRippleEffect(
                    startPoint: CGPoint(x: cardSize.width - 65, y: cardSize.height / 2), // Start near status pill
                    color: uiColorFor(status),
                    duration: rippleDuration,
                    radius: max(cardSize.width, cardSize.height),
                    fadeAfter: rippleFadeAfter
                )
                .frame(width: cardSize.width, height: cardSize.height)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
    
    private var cardContentView: some View {
        ZStack(alignment: .topTrailing) {
            // Main content of the card
            HStack(alignment: .center, spacing: 12) {
                // Company logo
                companyLogoView
                
                // Application details
                applicationDetailsView
                
                Spacer()
                
                // Application status pill with SHORTENED WIDTH
                statusPillView
            }
            .padding()
            
            // Link icon (if URL is provided) positioned at top-right
            if let url = application.jobListingURL, !url.isEmpty {
                Button(action: {
                    print("Paperclip tapped: \(url)")
                    // Show confirmation dialog instead of directly opening
                    if let urlString = application.jobListingURL, !urlString.isEmpty {
                        var finalUrlString = urlString
                        
                        // Add https:// if no scheme is present
                        if !urlString.contains("://") {
                            finalUrlString = "https://" + urlString
                        }
                        
                        print("Will ask to open URL: \(finalUrlString)")
                        if let urlObj = URL(string: finalUrlString) {
                            urlToOpen = urlObj
                            showUrlConfirmation = true
                        }
                    }
                }) {
                    Image(systemName: "link.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.blue)
                }
                .buttonStyle(ButtonWithTapArea())
                .padding(.top, -2)
                .padding(.trailing, 1) // Increased from 8 to position more to the right
            }
        }
    }
    
    private var companyLogoView: some View {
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
                .frame(width: 50, height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                // Fallback logo
                Image(systemName: "building.2")
                    .font(.system(size: 24))
                    .frame(width: 50, height: 50)
                    .background(Color.gray.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }
    
    private var applicationDetailsView: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Role name
            Text(application.roleName)
                .font(.headline)
            
            // Company name
            Text(application.companyName)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            // Date applied with label
            HStack(spacing: 4) {
                Text("Date Applied:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(formatDate(application.dateApplied))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var jobLinkView: some View {
        Group {
            if let url = application.jobListingURL, !url.isEmpty {
                Button(action: {
                    print("Paperclip tapped: \(url)")
                    // Updated to use confirmation dialog
                    if let urlString = application.jobListingURL, !urlString.isEmpty {
                        var finalUrlString = urlString
                        
                        // Add https:// if no scheme is present
                        if !urlString.contains("://") {
                            finalUrlString = "https://" + urlString
                        }
                        
                        print("Will ask to open URL: \(finalUrlString)")
                        if let urlObj = URL(string: finalUrlString) {
                            urlToOpen = urlObj
                            showUrlConfirmation = true
                        }
                    }
                }) {
                    Image(systemName: "link.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(.blue)
                }
                .buttonStyle(ButtonWithTapArea())
                .frame(height: 28)
            } else {
                // Empty space placeholder when no URL is present
                Color.clear
                    .frame(height: 28)
            }
        }
    }
    
    private var statusPillView: some View {
        // Fixed-width container to ensure consistent layout
        HStack(spacing: 2) {
            StatusPillView(
                currentStatus: application.status,
                targetStatus: targetStatus,
                isAnimating: showAnimation
            )
            
            // Status change button
            Image(systemName: "chevron.down")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .frame(width: 75, alignment: .trailing) // REDUCED WIDTH CONTAINER
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                showStatusOptions.toggle()
            }
        }
    }
    
    // IMPROVED STATUS OPTIONS VIEW
    private var statusOptionsView: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ApplicationStatus.allCases, id: \.self) { status in
                if status != application.status {
                    Button(action: {
                        // First close the dropdown with animation
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showStatusOptions = false
                        }
                        
                        // Wait a tiny bit before starting the update to ensure smooth transition
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            updateStatus(to: status)
                        }
                    }) {
                        HStack {
                            Text(status.rawValue)
                                .font(.footnote)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Circle()
                                .fill(statusColor(status))
                                .frame(width: 10, height: 10)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    if status != ApplicationStatus.allCases.last {
                        Divider()
                            .padding(.horizontal, 8)
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
        )
    }
    
    private var deleteConfirmationAlert: Alert {
        Alert(
            title: Text("Confirm Delete"),
            message: Text("Are you sure you want to delete this application? This action cannot be undone."),
            primaryButton: .destructive(Text("Delete")) {
                deleteApplication()
            },
            secondaryButton: .cancel()
        )
    }
    
    // MARK: - Functions
    
    // Format date to readable string
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
    
    // IMPROVED STATUS CHANGE HANDLER for better animation flow
    private func handleStatusChange(_ newStatus: ApplicationStatus) {
        if let status = targetStatus, status == newStatus {
            // This is our own update that just came back from Firestore
            // We're already showing the right status, so don't do anything
        } else if targetStatus != nil {
            // We're in the middle of an animation sequence, let it finish
        } else {
            // This is an external update we weren't expecting
            // Animate to the new state
            targetStatus = newStatus
            
            withAnimation(.easeOut(duration: pillExpandDuration)) {
                showAnimation = true
            }
            
            // Slight delay before starting the ripple effect
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                // Show ripple effect
                showRipple = true
                
                // Reset ripple effect after animation completes
                DispatchQueue.main.asyncAfter(deadline: .now() + rippleDuration) {
                    showRipple = false
                }
            }
            
            // Start the smooth transition back to normal state
            DispatchQueue.main.asyncAfter(deadline: .now() + pillExpandDuration * 2) {
                // Use withAnimation for smooth deactivation
                withAnimation(.easeInOut(duration: pillContractDuration)) {
                    showAnimation = false
                }
                
                // Reset state tracking after all animations complete
                DispatchQueue.main.asyncAfter(deadline: .now() + pillContractDuration + 0.1) {
                    // This needs to happen AFTER the animation is completely finished
                    targetStatus = nil
                }
            }
        }
    }
    
    // Get color for status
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
    
    // Get UIColor for status (for UIKit ripple effect)
    private func uiColorFor(_ status: ApplicationStatus) -> UIColor {
        switch status {
        case .waiting:
            return UIColor.orange
        case .interview:
            return UIColor.purple
        case .rejected:
            return UIColor.systemRed
        case .accepted:
            return UIColor.systemGreen
        case .offer:
            return UIColor.systemBlue
        }
    }
    
    // Delete application
    private func deleteApplication() {
        isUpdating = true
        
        Task {
            do {
                try await applicationService.deleteApplication(applicationId: application.id)
                
                await MainActor.run {
                    isUpdating = false
                }
            } catch {
                print("Error deleting application: \(error.localizedDescription)")
                await MainActor.run {
                    isUpdating = false
                }
            }
        }
    }
    
    // IMPROVED UPDATE STATUS FUNCTION for better animation sequence
    private func updateStatus(to newStatus: ApplicationStatus) {
        isUpdating = true
        
        // Set the target status for animation
        targetStatus = newStatus
        
        // Trigger status pill animation with smooth color transition
        withAnimation(.easeOut(duration: pillExpandDuration)) {
            showAnimation = true
        }
        
        Task {
            do {
                try await applicationService.updateApplicationStatus(applicationId: application.id, newStatus: newStatus)
                
                // Animations after successful update
                await MainActor.run {
                    isUpdating = false
                    
                    // Show ripple effect with a small delay to ensure smooth transition
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        showRipple = true
                        
                        // Reset ripple effect after animation completes
                        DispatchQueue.main.asyncAfter(deadline: .now() + rippleDuration) {
                            showRipple = false
                        }
                    }
                    
                    // Start the smooth transition back to normal state after the pill animation completes
                    DispatchQueue.main.asyncAfter(deadline: .now() + pillExpandDuration * 2) {
                        // Use withAnimation for smooth deactivation
                        withAnimation(.easeInOut(duration: pillContractDuration)) {
                            showAnimation = false
                        }
                        
                        // Reset status tracking after all animations complete and after
                        // the application.status has been updated by Firestore
                        DispatchQueue.main.asyncAfter(deadline: .now() + pillContractDuration + 0.1) {
                            // By this point, application.status should match our targetStatus
                            if application.status == targetStatus {
                                targetStatus = nil
                            }
                        }
                    }
                }
            } catch {
                print("Error updating application status: \(error.localizedDescription)")
                await MainActor.run {
                    isUpdating = false
                    showAnimation = false
                    showRipple = false
                    targetStatus = nil
                }
            }
        }
    }
}

// Custom button style with enlarged tap area
struct ButtonWithTapArea: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())  // Makes the entire area tappable
            .frame(width: 44, height: 44)  // Ensures minimum tap target size of 44x44
            .scaleEffect(configuration.isPressed ? 0.9 : 1.0)  // Adds feedback when pressed
            .animation(.easeOut(duration: 0.2), value: configuration.isPressed)
    }
}

// Status Pill View - MODIFIED with SHORTER WIDTH
struct StatusPillView: View {
    var currentStatus: ApplicationStatus
    var targetStatus: ApplicationStatus?
    var isAnimating: Bool
    
    // Animation durations
    private let expandDuration: Double = 0.4
    private let contractDuration: Double = 0.5
    
    var body: some View {
        Text(targetStatus?.rawValue ?? currentStatus.rawValue)
            .font(.footnote)
            .lineLimit(1)               // Prevent text wrapping
            .truncationMode(.tail)      // Use ellipsis if text is too long
            .frame(width: 55)           // REDUCED WIDTH from 70 to 55
            .padding(.horizontal, 6)    // REDUCED horizontal padding from 10 to 6
            .padding(.vertical, 5)      // Kept vertical padding the same
            .background(
                Capsule()
                    .fill(pillColor.opacity(pillOpacity))
                    .scaleEffect(pillScale)
                    .animation(
                        isAnimating ?
                            .easeOut(duration: expandDuration) :
                            .easeInOut(duration: contractDuration),
                        value: isAnimating
                    )
            )
            .foregroundColor(pillColor)
            .animation(.easeInOut(duration: 0.3), value: pillColor)
    }
    
    private var pillColor: Color {
        if let targetStatus = targetStatus {
            return statusColor(targetStatus)
        }
        return statusColor(currentStatus)
    }
    
    private var pillOpacity: Double {
        return isAnimating ? 0.8 : 0.2
    }
    
    private var pillScale: CGFloat {
        return isAnimating ? 1.2 : 1.0
    }
    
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
