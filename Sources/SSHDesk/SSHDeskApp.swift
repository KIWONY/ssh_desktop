import SwiftUI

@main
struct SSHDeskApp: App {
    @StateObject private var profiles = ProfileStore()

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(profiles)
                .frame(minWidth: 860, minHeight: 560)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("새 서버 추가") { NotificationCenter.default.post(name: .addSSHProfile, object: nil) }
                    .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}

extension Notification.Name {
    static let addSSHProfile = Notification.Name("addSSHProfile")
}
