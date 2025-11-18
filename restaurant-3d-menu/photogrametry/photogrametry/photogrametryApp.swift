//
//  photogrametryApp.swift
//  photogrametry
//
//  Created by Diego Henrick on 21/10/25.
//

// ProcessorApp.swift (macOS target)
import SwiftUI
import FirebaseCore

@main
struct ProcessorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        print("🔥 Firebase configure (macOS)")
        FirebaseApp.configure()
      if let app = FirebaseApp.app() {
          print("🔥 Firebase projectID:", app.options.projectID)
          print("🔥 Firebase storageBucket:", app.options.storageBucket ?? "nil")
          print("🔥 Firebase appID:", app.options.googleAppID)
      }

    }
}
