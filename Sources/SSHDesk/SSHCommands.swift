import AppKit
import Foundation

enum SSHCommands {
    static func openTerminal(for profile: ConnectionProfile) throws {
        var arguments = ["/usr/bin/ssh", "-tt", "-p", String(profile.port)]
        if profile.authenticationMethod == .password {
            arguments += ["-o", "BatchMode=no",
                          "-o", "PubkeyAuthentication=no",
                          "-o", "PasswordAuthentication=yes",
                          "-o", "KbdInteractiveAuthentication=yes",
                          "-o", "NumberOfPasswordPrompts=1",
                          "-o", "PreferredAuthentications=password,keyboard-interactive"]
        } else if !profile.identityFile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            arguments += ["-i", profile.identityFile]
        }
        arguments += ["--", profile.destination]
        let command = arguments.map(shellQuote).joined(separator: " ")
        let script = "tell application \"Terminal\" to do script \"\(appleScriptQuote(command))\""
        var error: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&error)
        if let error {
            throw NSError(domain: "SSHDesk", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: error[NSAppleScript.errorMessage] as? String ?? "Terminal을 열지 못했습니다."])
        }
    }

    static func upload(_ file: URL, to profile: ConnectionProfile, remotePath: String,
                       folderContentsOnly: Bool = false,
                       onOutput: @escaping (String) -> Void,
                       completion: @escaping (Result<Void, Error>) -> Void) {
        var arguments = scpOptions(profile)
        let isDirectory = (try? file.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        var sources = [file]
        if isDirectory && folderContentsOnly {
            do {
                sources = try FileManager.default.contentsOfDirectory(
                    at: file,
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: []
                )
            } catch {
                completion(.failure(error))
                return
            }
            guard !sources.isEmpty else {
                completion(.failure(NSError(
                    domain: "SSHDesk",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "선택한 폴더가 비어 있어 전송할 내용이 없습니다."]
                )))
                return
            }
        }
        let containsDirectory = sources.contains {
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        }
        if containsDirectory { arguments.append("-r") }
        let destinationPath = remotePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "~/" : remotePath.trimmingCharacters(in: .whitespacesAndNewlines)
        arguments.append("--")
        arguments += sources.map(\.path)
        arguments.append("\(profile.destination):\(destinationPath)")
        runSCP(arguments, for: profile, onOutput: onOutput, completion: completion)
    }

    static func download(_ remotePath: String, from profile: ConnectionProfile, to localURL: URL,
                         recursive: Bool,
                         onOutput: @escaping (String) -> Void,
                         completion: @escaping (Result<Void, Error>) -> Void) {
        var arguments = scpOptions(profile)
        if recursive { arguments.append("-r") }
        arguments += ["--", "\(profile.destination):\(remotePath)"]
        arguments.append(localURL.path)
        runSCP(arguments, for: profile, onOutput: onOutput, completion: completion)
    }

    private static func scpOptions(_ profile: ConnectionProfile) -> [String] {
        var arguments = ["-v", "-P", String(profile.port)]
        if profile.authenticationMethod == .password {
            arguments += ["-o", "BatchMode=no",
                          "-o", "PubkeyAuthentication=no",
                          "-o", "PasswordAuthentication=yes",
                          "-o", "KbdInteractiveAuthentication=yes",
                          "-o", "NumberOfPasswordPrompts=1",
                          "-o", "PreferredAuthentications=password,keyboard-interactive"]
        } else {
            arguments += ["-o", "BatchMode=yes"]
        }
        if profile.authenticationMethod == .keyFile,
           !profile.identityFile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            arguments += ["-i", profile.identityFile]
        }
        return arguments
    }

    private static func runSCP(_ arguments: [String],
                               for profile: ConnectionProfile,
                               onOutput: @escaping (String) -> Void,
                               completion: @escaping (Result<Void, Error>) -> Void) {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/scp")
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = output
        if profile.authenticationMethod == .password {
            guard let helperURL = askPassHelperURL else {
                completion(.failure(NSError(
                    domain: "SSHDesk",
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "비밀번호 입력 도구를 찾을 수 없습니다. 앱을 다시 설치해 주세요."]
                )))
                return
            }
            var environment = ProcessInfo.processInfo.environment
            environment["SSH_ASKPASS"] = helperURL.path
            environment["SSH_ASKPASS_REQUIRE"] = "force"
            process.environment = environment
            process.standardInput = FileHandle.nullDevice
        }

        do {
            try process.run()
            try? output.fileHandleForWriting.close()
            DispatchQueue.global(qos: .userInitiated).async {
                let handle = output.fileHandleForReading
                var pending = ""
                var accumulated = ""
                while true {
                    let data = handle.availableData
                    if data.isEmpty { break }
                    let chunk = String(decoding: data, as: UTF8.self)
                    accumulated += chunk
                    if accumulated.count > 20_000 {
                        accumulated = String(accumulated.suffix(20_000))
                    }
                    pending += chunk.replacingOccurrences(of: "\r", with: "\n")
                    let lines = pending.components(separatedBy: .newlines)
                    pending = lines.last ?? ""
                    for line in lines.dropLast() where !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        let outputLine = line
                        DispatchQueue.main.async { onOutput(outputLine) }
                    }
                }
                if !pending.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let finalLine = pending
                    DispatchQueue.main.async { onOutput(finalLine) }
                }
                process.waitUntilExit()
                let message = accumulated.trimmingCharacters(in: .whitespacesAndNewlines)
                DispatchQueue.main.async {
                    if process.terminationStatus == 0 {
                        completion(.success(()))
                    } else {
                        let detail = message.isEmpty ? "scp 종료 코드: \(process.terminationStatus)" : message
                        completion(.failure(NSError(domain: "SSHDesk", code: Int(process.terminationStatus),
                                                    userInfo: [NSLocalizedDescriptionKey: detail])))
                    }
                }
            }
        } catch {
            completion(.failure(error))
        }
    }

    private static var askPassHelperURL: URL? {
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent("ssh-askpass.sh"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("scripts/ssh-askpass.sh")
        ].compactMap { $0 }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func appleScriptQuote(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}
