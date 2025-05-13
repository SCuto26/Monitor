//
//  MonitorAppDelegate.swift
//  Monitor
//
//  Created on 5/5/25.
//

import Foundation
import UIKit
import Firebase

class MonitorAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions:
                     [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        return true
    }
}
