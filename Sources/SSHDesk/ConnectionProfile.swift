import Foundation

struct ConnectionProfile: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = "새 서버"
    var host = ""
    var username = ""
    var port = 22
    var identityFile = ""
    var remoteDirectory = "~/"

    var destination: String {
        let safeHost = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
        return "\(username)@\(safeHost)"
    }

    var isReady: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (1...65535).contains(port)
    }
}
