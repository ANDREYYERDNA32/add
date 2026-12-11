import SwiftUI

@main
struct Mazda3MonitorApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true } // экран не гаснет
        }
    }
}
