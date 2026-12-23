import SwiftUI

@main
struct AdBlockerApp: App {
    @StateObject private var model = BlockerModel()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(model)
        }
    }
}
