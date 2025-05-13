//
//  CompanyLogo.swift
//  Monitor
//
//  Created on 5/5/25.
//

import Foundation

struct LogoSearchResult: Identifiable, Codable {
    let name: String
    let domain: String
    
    // Add id for Identifiable conformance
    var id: String { domain }
    
    // Computed property to get the logo URL with Clearbit
    func logoUrlWithKey(apiKey: String) -> String {
        // Clearbit doesn't require an API key in the URL for logo fetching
        return "https://logo.clearbit.com/\(domain)?size=128"
    }
}

class LogoService {
    public let apiKey: String
    private let dnsLookupURL = "https://dns-lookup1.p.rapidapi.com/domain-info"
    
    init() {
        // Get API key from Info.plist
        if let key = Bundle.main.object(forInfoDictionaryKey: "RapidAPIKey") as? String {
            self.apiKey = key
        } else {
            // Fallback to hardcoded key
            self.apiKey = "your_rapidapi_key_here"
            print("Warning: RapidAPIKey not found in Info.plist")
        }
    }
    
    func searchLogos(query: String) async throws -> [LogoSearchResult] {
        // Step 1: Convert company name to possible domain name
        let companyNameFormatted = query.lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
        
        // Try common TLDs
        let possibleDomains = [
            "\(companyNameFormatted).com",
            "\(companyNameFormatted).org",
            "\(companyNameFormatted).io",
            "\(companyNameFormatted).co"
        ]
        
        var results: [LogoSearchResult] = []
        
        // Check each domain by trying to load the logo
        for domain in possibleDomains {
            // Validate if the domain exists by checking if logo loads
            let testURL = URL(string: "https://logo.clearbit.com/\(domain)")!
            
            do {
                let (_, response) = try await URLSession.shared.data(from: testURL)
                
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                    // Logo found, domain is likely valid
                    results.append(LogoSearchResult(
                        name: query,  // Use original company name
                        domain: domain
                    ))
                }
            } catch {
                // Domain may not exist or logo not found, continue to next domain
                continue
            }
        }
        
        // If no results from simple approach, try to use the DNS lookup API
        if results.isEmpty {
            return try await searchUsingDNS(query: query)
        }
        
        return results
    }
    
    private func searchUsingDNS(query: String) async throws -> [LogoSearchResult] {
        guard let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(dnsLookupURL)?domain=\(encodedQuery).com") else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(apiKey, forHTTPHeaderField: "X-RapidAPI-Key")
        request.addValue("dns-lookup1.p.rapidapi.com", forHTTPHeaderField: "X-RapidAPI-Host")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            
            print("Response status: \(httpResponse.statusCode)")
            
            if httpResponse.statusCode != 200 {
                if let responseText = String(data: data, encoding: .utf8) {
                    print("Error response: \(responseText)")
                }
                throw URLError(.badServerResponse)
            }
            
            // For debugging
            if let responseString = String(data: data, encoding: .utf8) {
                print("Response body: \(responseString)")
            }
            
            // Simple approach - just use the domain from the query with .com
            let simpleDomain = query.lowercased()
                .replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: "") + ".com"
            
            return [LogoSearchResult(
                name: query,
                domain: simpleDomain
            )]
            
        } catch {
            print("Network or decoding error: \(error.localizedDescription)")
            
            // Fallback to basic approach if API fails
            let simpleDomain = query.lowercased()
                .replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: "") + ".com"
            
            return [LogoSearchResult(
                name: query,
                domain: simpleDomain
            )]
        }
    }
}
