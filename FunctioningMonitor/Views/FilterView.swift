//
//  FilterView.swift
//  Monitor
//
//  Updated with repositioned buttons
//

import SwiftUI

enum FilterType {
    case company
    case role
    case status
    case none
}

struct FilterView: View {
    @EnvironmentObject var applicationService: ApplicationService
    @Environment(\.dismiss) var dismiss
    
    // Active filter type
    @State private var activeFilter: FilterType = .none
    
    // Filter values
    @State private var companyFilter = ""
    @State private var roleFilter = ""
    @State private var statusFilter: ApplicationStatus?
    
    // For real-time filtering
    @State private var isApplyingFilter = false
    
    // Colors
    let lightBlue = Color(red: 0.5, green: 0.7, blue: 0.9)
    let darkBlue = Color(red: 0.1, green: 0.2, blue: 0.4)
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with Clear button in top right
            HStack {
                Button(action: {
                    // Just dismiss without saving
                    dismiss()
                }) {
                    Text("Cancel")
                        .foregroundColor(darkBlue)
                }
                
                Spacer()
                
                Text("Filter")
                    .font(.headline)
                    .foregroundColor(darkBlue)
                
                Spacer()
                
                // Clear Filter button now in top right - in RED
                Button(action: {
                    clearAllFilters()
                }) {
                    Text("Clear Filter")
                        .foregroundColor(.red)
                        .fontWeight(.medium)
                }
            }
            .padding()
            .background(Color.white)
            
            // Divider
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(height: 1)
            
            // Filter type selector
            HStack(spacing: 15) {
                // Company pill
                filterPill(type: .company, title: "Company")
                
                // Role pill
                filterPill(type: .role, title: "Role")
                
                // Status pill
                filterPill(type: .status, title: "Status")
                
                Spacer()
            }
            .padding(.horizontal)
            .padding(.top, 16)
            .padding(.bottom, 10)
            
            // Divider
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(height: 1)
            
            // Filter input area
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Only show the appropriate filter input based on activeFilter
                    switch activeFilter {
                    case .company:
                        companyFilterView
                    case .role:
                        roleFilterView
                    case .status:
                        statusFilterView
                    case .none:
                        placeholderView
                    }
                }
                .padding()
            }
            
            Spacer()
            
            // Apply button now at the bottom - in BLUE
            Button(action: {
                applyFilters()
            }) {
                Text("Apply")
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.blue)
                    .cornerRadius(10)
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
        .background(Color(UIColor.systemGroupedBackground))
        .onAppear {
            // Initialize filters based on any existing filters in the service
            companyFilter = applicationService.companyFilter ?? ""
            roleFilter = applicationService.roleFilter ?? ""
            statusFilter = applicationService.statusFilter
            
            // Set the active filter if one is already applied
            if applicationService.companyFilter != nil {
                activeFilter = .company
            } else if applicationService.roleFilter != nil {
                activeFilter = .role
            } else if applicationService.statusFilter != nil {
                activeFilter = .status
            }
        }
    }
    
    // MARK: - Components
    
    // Pill shaped filter option
    private func filterPill(type: FilterType, title: String) -> some View {
        Button(action: {
            withAnimation {
                activeFilter = type
            }
        }) {
            Text(title)
                .font(.subheadline)
                .fontWeight(activeFilter == type ? .bold : .regular)
                .foregroundColor(activeFilter == type ? .white : darkBlue)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(activeFilter == type ? darkBlue : lightBlue.opacity(0.3))
                )
        }
    }
    
    // Company filter input view
    private var companyFilterView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Filter by Company")
                .font(.headline)
                .foregroundColor(darkBlue)
            
            TextField("Enter company name", text: $companyFilter)
                .padding()
                .background(Color.white)
                .cornerRadius(10)
                .onChange(of: companyFilter) { _ in
                    // Apply filter in real-time as user types
                    applyRealTimeFilter()
                }
                
            // Show current filtering results
            if isApplyingFilter {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Filtering...")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                .padding(.top, 4)
            }
        }
    }
    
    // Role filter input view
    private var roleFilterView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Filter by Role")
                .font(.headline)
                .foregroundColor(darkBlue)
            
            TextField("Enter role title", text: $roleFilter)
                .padding()
                .background(Color.white)
                .cornerRadius(10)
                .onChange(of: roleFilter) { _ in
                    // Apply filter in real-time as user types
                    applyRealTimeFilter()
                }
                
            // Show current filtering results
            if isApplyingFilter {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Filtering...")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                .padding(.top, 4)
            }
        }
    }
    
    // Status filter input view - dropdown style
    private var statusFilterView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Filter by Status")
                .font(.headline)
                .foregroundColor(darkBlue)
            
            // Status options list with nice styling
            VStack(spacing: 0) {
                ForEach(ApplicationStatus.allCases, id: \.self) { status in
                    Button(action: {
                        statusFilter = status
                        // Apply filter immediately when status changes
                        applyRealTimeFilter()
                    }) {
                        HStack {
                            Text(status.rawValue)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            if statusFilter == status {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 0)
                                .fill(statusFilter == status ? Color.blue.opacity(0.1) : Color.white)
                        )
                    }
                    
                    Divider()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
        }
    }
    
    // Placeholder view when no filter is selected
    private var placeholderView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 60))
                .foregroundColor(darkBlue.opacity(0.2))
            
            Text("Select a filter option above")
                .font(.headline)
                .foregroundColor(darkBlue.opacity(0.6))
                .multilineTextAlignment(.center)
            
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Functions
    
    // Apply filters function
    private func applyFilters() {
        // Apply only the active filter
        applicationService.companyFilter = (activeFilter == .company && !companyFilter.isEmpty) ? companyFilter : nil
        applicationService.roleFilter = (activeFilter == .role && !roleFilter.isEmpty) ? roleFilter : nil
        applicationService.statusFilter = (activeFilter == .status) ? statusFilter : nil
        
        // Setup listener with new filters
        applicationService.setupListener()
        
        // Dismiss view
        dismiss()
    }
    
    // Clear all filters
    private func clearAllFilters() {
        // Reset all filter values
        companyFilter = ""
        roleFilter = ""
        statusFilter = nil
        activeFilter = .none
        
        // Clear filters in service
        applicationService.resetFilters()
        
        // Dismiss view
        dismiss()
    }
    
    // Clear current filter
    private func clearCurrentFilter() {
        switch activeFilter {
        case .company:
            companyFilter = ""
        case .role:
            roleFilter = ""
        case .status:
            statusFilter = nil
        case .none:
            break
        }
        
        // Apply real-time filter update
        applyRealTimeFilter()
    }
    
    // Apply filter in real-time with debounce
    private func applyRealTimeFilter() {
        // Show filtering indicator
        isApplyingFilter = true
        
        // Apply only the active filter
        applicationService.companyFilter = (activeFilter == .company && !companyFilter.isEmpty) ? companyFilter : nil
        applicationService.roleFilter = (activeFilter == .role && !roleFilter.isEmpty) ? roleFilter : nil
        applicationService.statusFilter = (activeFilter == .status) ? statusFilter : nil
        
        // Debounce to avoid too many database queries in rapid succession
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // Setup listener with new filters
            applicationService.setupListener()
            
            // Hide filtering indicator
            isApplyingFilter = false
        }
    }
}

struct FilterView_Previews: PreviewProvider {
    static var previews: some View {
        FilterView()
            .environmentObject(ApplicationService())
    }
}
