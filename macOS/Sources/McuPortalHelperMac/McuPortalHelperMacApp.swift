import SwiftUI

@main
struct McuPortalHelperMacApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 900, minHeight: 620)
                .preferredColorScheme(.light)
                .tint(Color(red: 0.06, green: 0.43, blue: 0.39))
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
                .environmentObject(model)
                .frame(width: 520, height: 560)
                .preferredColorScheme(.light)
        }
    }
}
