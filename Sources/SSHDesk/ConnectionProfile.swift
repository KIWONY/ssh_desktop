import Foundation

enum SSHAuthenticationMethod: String, Codable, CaseIterable, Hashable {
    case keyFile
    case password
}

struct ConnectionProfile: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = "새 서버"
    var host = ""
    var username = ""
    var port = 22
    var authenticationMethod = SSHAuthenticationMethod.keyFile
    var identityFile = ""

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case host
        case username
        case port
        case authenticationMethod
        case identityFile
    }

    init(id: UUID = UUID(), name: String = "새 서버", host: String = "", username: String = "",
         port: Int = 22, authenticationMethod: SSHAuthenticationMethod = .keyFile, identityFile: String = "") {
        self.id = id
        self.name = name
        self.host = host
        self.username = username
        self.port = port
        self.authenticationMethod = authenticationMethod
        self.identityFile = identityFile
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? "새 서버"
        host = try values.decodeIfPresent(String.self, forKey: .host) ?? ""
        username = try values.decodeIfPresent(String.self, forKey: .username) ?? ""
        port = try values.decodeIfPresent(Int.self, forKey: .port) ?? 22
        authenticationMethod = try values.decodeIfPresent(SSHAuthenticationMethod.self, forKey: .authenticationMethod) ?? .keyFile
        identityFile = try values.decodeIfPresent(String.self, forKey: .identityFile) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(name, forKey: .name)
        try values.encode(host, forKey: .host)
        try values.encode(username, forKey: .username)
        try values.encode(port, forKey: .port)
        try values.encode(authenticationMethod, forKey: .authenticationMethod)
        try values.encode(identityFile, forKey: .identityFile)
    }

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
