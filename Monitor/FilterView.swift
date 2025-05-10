//
//  FilterView.swift
//  Monitor
//
//  Created on 5/5/25.
//

import SwiftUI

struct FilterView: View {
    @EnvironmentObject var applicationService: ApplicationService
    
    @Binding var isPresented: Bool
    
    @State private var companyFilter = ""
    @State private var roleFilter = ""
    @State private var statusFilter: ApplicationStatus?
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Company")) {
                    TextField("Filter by company name", text: $companyFilter)
                }
                
                Section(header: Text("Role")) {
                    TextField("Filter by role", text: $roleFilter)
                }
                
                Section(header: Text("Status")) {
                    Picker("Application Status", selection: $statusFilter) {
                        Text("All").tag(nil as ApplicationStatus?)
                        ForEach(ApplicationStatus.allCases, id: \.self) { status in
                            Text(status.rawValue).tag(status as ApplicationStatus?)
                        }
                    }
                }
                
                Section {
                    Button(action: {
                        applyFilters()
                    }) {
                        Text("Apply Filters")
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.white)
                            .padding(.vertical, 10)
                            .background(Color.blue)
                            .cornerRadius(8)
                    }
                    
                    Button(action: {
                        resetFilters()
                    }) {
                        Text("Reset All Filters")
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.red)
                            .padding(.vertical, 10)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
            }
            .navigationTitle("Filter Applications")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("Cancel") {
                    isPresented = false
                }
            )
            .onAppear {
                // Initialize filter states from service
                companyFilter = applicationService.companyFilter ?? ""
                roleFilter = applicationService.roleFilter ?? ""
                statusFilter = applicationService.statusFilter
            }
        }
    }
    
    private func applyFilters() {
        // Update filters in service
        applicationService.companyFilter = companyFilter.isEmpty ? nil : companyFilter
        applicationService.roleFilter = roleFilter.isEmpty ? nil : roleFilter
        applicationService.statusFilter = statusFilter
        
        // Reset and restart listener with new filters
        applicationService.setupListener()
        
        isPresented = false
    }
    
    private func resetFilters() {
        companyFilter = ""
        roleFilter = ""
        statusFilter = nil
        
        // Reset filters in service
        applicationService.resetFilters()
        
        isPresented = false
    }
}
