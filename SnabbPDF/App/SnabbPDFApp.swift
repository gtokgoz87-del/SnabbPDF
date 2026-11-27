import SwiftUI

@main
struct SnabbPDFApp: App {
    @StateObject private var docs = DocumentStore()
    @StateObject private var store = StoreManager()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(docs)
                .environmentObject(store)
        }
    }
}
