import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum SSHDeskTheme {
    static let accent = Color(red: 0.20, green: 0.46, blue: 0.86)
    static let success = Color(red: 0.18, green: 0.62, blue: 0.40)
    static let warning = Color(red: 0.82, green: 0.40, blue: 0.18)
    static let logBackground = Color(red: 0.08, green: 0.10, blue: 0.13)
    static let logText = Color(red: 0.82, green: 0.87, blue: 0.93)
    static let logHint = Color(red: 0.57, green: 0.63, blue: 0.71)
}

private struct FriendlyGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            configuration.label
                .font(.headline)
                .foregroundColor(.primary)
            configuration.content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        }
    }
}

struct MainView: View {
    @EnvironmentObject private var store: ProfileStore
    @State private var selectedID: UUID?
    @State private var editingProfile: ConnectionProfile?
    @State private var showingDeleteConfirmation = false

    private var selectedProfile: ConnectionProfile? {
        store.profiles.first { $0.id == selectedID }
    }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                List(selection: $selectedID) {
                    Section("저장된 서버") {
                        ForEach(store.profiles) { profile in
                            Label {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(profile.name).fontWeight(.medium)
                                    Text(profile.username.isEmpty ? profile.host : "\(profile.username)@\(profile.host)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "server.rack")
                                    .foregroundStyle(.tint)
                            }
                            .tag(profile.id)
                            .contextMenu {
                                Button("편집") { edit(profile) }
                                Button("삭제", role: .destructive) {
                                    selectedID = profile.id
                                    showingDeleteConfirmation = true
                                }
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()
                Button { addProfile() } label: {
                    Label("서버 추가하기", systemImage: "plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .padding(12)
            }
            .navigationTitle("기원 SSH 데스크")
        } detail: {
            if let profile = selectedProfile {
                ConnectionDetail(profile: profile,
                                 onEdit: { edit(profile) },
                                 onDelete: { showingDeleteConfirmation = true })
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "terminal")
                        .font(.system(size: 40))
                        .foregroundColor(SSHDeskTheme.accent)
                    VStack(spacing: 6) {
                        Text("서버를 선택하세요")
                            .font(.title2.weight(.semibold))
                        Text("SSH 접속 정보를 추가하면 여기서 연결하고 파일을 주고받을 수 있습니다.")
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    Button("서버 추가") { addProfile() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .groupBoxStyle(FriendlyGroupBoxStyle())
        .tint(SSHDeskTheme.accent)
        .sheet(item: $editingProfile) { profile in
            ProfileEditor(profile: profile) { saved in
                store.save(saved)
                selectedID = saved.id
                editingProfile = nil
            } onCancel: {
                editingProfile = nil
            }
        }
        .confirmationDialog("이 서버 연결을 삭제할까요?", isPresented: $showingDeleteConfirmation,
                            titleVisibility: .visible) {
            Button("삭제", role: .destructive) {
                if let profile = selectedProfile {
                    store.delete(profile)
                    selectedID = store.profiles.first?.id
                }
            }
            Button("취소", role: .cancel) { }
        }
        .onReceive(NotificationCenter.default.publisher(for: .addSSHProfile)) { _ in addProfile() }
        .onAppear {
            if selectedID == nil { selectedID = store.profiles.first?.id }
        }
        .onChange(of: store.profiles) { profiles in
            if selectedID == nil || !profiles.contains(where: { $0.id == selectedID }) {
                selectedID = profiles.first?.id
            }
        }
    }

    private func addProfile() {
        editingProfile = ConnectionProfile()
    }

    private func edit(_ profile: ConnectionProfile) {
        editingProfile = profile
    }
}

private enum TransferDirection: Hashable {
    case upload
    case download
}

private enum FolderUploadMode: Hashable {
    case folder
    case contents
}

private struct ConnectionDetail: View {
    let profile: ConnectionProfile
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var downloadPath = ""
    @State private var localUploadPath = ""
    @State private var remoteUploadPath = "~/"
    @State private var pendingUploadURL: URL?
    @State private var folderUploadMode: FolderUploadMode = .folder
    @State private var isDropTarget = false
    @State private var transferDirection: TransferDirection = .upload
    @State private var isTransferring = false
    @State private var transferMessage: String?
    @State private var transferLogs: [String] = []
    @State private var showingTransferError = false
    @State private var showingUploadConfirmation = false

    private var normalizedRemoteUploadPath: String {
        let path = remoteUploadPath.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? "~/" : path
    }

    private var pendingUploadIsDirectory: Bool {
        guard let pendingUploadURL else { return false }
        return (try? pendingUploadURL.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    private var uploadDestinationPath: String {
        let path = normalizedRemoteUploadPath
        guard pendingUploadIsDirectory, folderUploadMode == .contents, !path.hasSuffix("/") else { return path }
        return path + "/"
    }

    private var localUploadPathBinding: Binding<String> {
        Binding(
            get: { localUploadPath },
            set: { value in
                localUploadPath = value
                guard let pendingUploadURL else { return }
                let path = URL(fileURLWithPath: (value as NSString).expandingTildeInPath).standardizedFileURL.path
                if path != pendingUploadURL.standardizedFileURL.path {
                    self.pendingUploadURL = nil
                }
            }
        )
    }

    private var isUploadSelectionReady: Bool {
        guard let pendingUploadURL else { return false }
        let enteredPath = (localUploadPath as NSString).expandingTildeInPath
        return URL(fileURLWithPath: enteredPath).standardizedFileURL.path == pendingUploadURL.standardizedFileURL.path
    }

    private var uploadConfirmationMessage: String {
        guard let pendingUploadURL else { return "전송할 항목을 선택해 주세요." }
        let mode = pendingUploadIsDirectory
            ? "\n전송 범위: \(folderUploadMode == .contents ? "폴더 안 내용만" : "폴더째")"
            : ""
        return "로컬: \(pendingUploadURL.path)\(mode)\n원격: \(profile.destination):\(uploadDestinationPath)\n같은 이름의 파일이 있으면 덮어쓸 수 있습니다."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(profile.name).font(.largeTitle.bold())
                    HStack(spacing: 7) {
                        Image(systemName: "network").foregroundColor(SSHDeskTheme.accent)
                        Text("\(profile.destination) · 포트 \(profile.port)")
                            .foregroundColor(.secondary)
                    }
                    .font(.callout)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(SSHDeskTheme.accent.opacity(0.09))
                    .clipShape(Capsule())
                }
                Spacer()
                Button("편집", systemImage: "pencil", action: onEdit)
                Menu {
                    Button("서버 삭제", role: .destructive, action: onDelete)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
            }

            GroupBox("접속 정보") {
                VStack(alignment: .leading, spacing: 12) {
                    ProfileInfoRow(label: "호스트", value: profile.host)
                    ProfileInfoRow(label: "사용자 이름", value: profile.username)
                    ProfileInfoRow(label: "포트", value: String(profile.port))
                    ProfileInfoRow(label: "인증 방식", value: profile.authenticationMethod == .password ? "비밀번호 (연결할 때 입력)" : "키 파일 / ssh-agent")
                    if profile.authenticationMethod == .keyFile {
                        ProfileInfoRow(label: "키 파일", value: profile.identityFile.isEmpty ? "기본 SSH 설정 / ssh-agent" : profile.identityFile)
                    }
                    Divider()
                    Label(profile.authenticationMethod == .password
                          ? "비밀번호는 저장하지 않으며 연결할 때마다 입력합니다."
                          : "개인 키 내용은 저장하지 않습니다. 선택한 키 파일의 경로만 저장합니다.", systemImage: "lock.fill")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            GroupBox("SSH 터미널") {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("macOS Terminal에서 서버에 접속합니다.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("터미널로 접속", systemImage: "arrow.up.right.square") {
                        connect()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!profile.isReady)
                }
                .padding(4)
            }

            GroupBox("파일 전송 · SCP") {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Spacer()
                        Button("전송 입력값 초기화", systemImage: "arrow.counterclockwise") {
                            resetTransferFields()
                        }
                        .disabled(isTransferring)
                        .help("파일 경로, 원격 위치, 로그를 초기화합니다. 서버 접속 정보는 유지됩니다.")
                    }

                    Picker("전송 방향", selection: $transferDirection) {
                        Text("로컬 → 원격").tag(TransferDirection.upload)
                        Text("원격 → 로컬").tag(TransferDirection.download)
                    }
                    .pickerStyle(.segmented)
                    .disabled(isTransferring)

                    if transferDirection == .upload {
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("원격 업로드 위치")
                                    .font(.callout.weight(.medium))
                                TextField("예: ~/uploads/ 또는 ~/uploads/report.zip", text: $remoteUploadPath)
                                    .textFieldStyle(.roundedBorder)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("예: 로컬 /projects 안의 파일들을 원격 /projects/ 안에 바로 넣으려면:")
                                    Text("1. ‘폴더 선택…’에서 로컬 /projects를 선택")
                                    Text("2. ‘폴더 안 내용만’을 선택하고 원격 위치에 /projects/ 입력")
                                    Text("결과: 원격 /projects/readme.txt. ‘폴더째’를 고르면 /projects/projects/readme.txt처럼 폴더가 한 단계 더 생깁니다.")
                                    Text("파일은 원격 /projects/로 보내면 원래 파일명이 유지됩니다. /projects/new-name.zip처럼 파일명까지 쓰면 그 이름으로 저장됩니다.")
                                    Text("폴더 위치에는 끝에 /를 붙이세요. 원격 대상 폴더는 미리 만들어 두어야 합니다.")
                                }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("로컬 파일 또는 폴더")
                                    .font(.callout.weight(.medium))
                                HStack {
                                    Button("파일 선택…", systemImage: "doc") { chooseUploadFile() }
                                        .disabled(!profile.isReady || isTransferring)
                                    Button("폴더 선택…", systemImage: "folder") { chooseUploadFolder() }
                                        .disabled(!profile.isReady || isTransferring)
                                }
                            }
                            HStack(spacing: 10) {
                                TextField("또는 로컬 경로 (예: ~/Downloads/archive.zip)", text: localUploadPathBinding)
                                    .textFieldStyle(.roundedBorder)
                                Button("경로 확인") { prepareUploadFromEnteredPath() }
                                    .disabled(!profile.isReady || isTransferring || localUploadPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                            if let pendingUploadURL {
                                let values = try? pendingUploadURL.resourceValues(forKeys: [.isDirectoryKey])
                                Label("업로드 준비됨 · \(values?.isDirectory == true ? "폴더" : "파일"): \(pendingUploadURL.lastPathComponent)",
                                      systemImage: values?.isDirectory == true ? "folder.fill" : "doc.fill")
                                    .font(.callout)
                                    .foregroundStyle(SSHDeskTheme.success)
                                    .textSelection(.enabled)
                                if values?.isDirectory == true {
                                    Picker("폴더 전송 방식", selection: $folderUploadMode) {
                                        Text("폴더째").tag(FolderUploadMode.folder)
                                        Text("폴더 안 내용만").tag(FolderUploadMode.contents)
                                    }
                                    .pickerStyle(.segmented)
                                    .disabled(isTransferring)
                                }
                            }
                            HStack {
                                Spacer()
                                Button("업로드하기", systemImage: "arrow.up.doc.fill") {
                                    showingUploadConfirmation = true
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(!profile.isReady || isTransferring || !isUploadSelectionReady)
                            }
                            Label(isDropTarget ? "놓으면 업로드 준비가 됩니다" : "파일 또는 폴더를 이곳에 드래그 앤 드롭", systemImage: "arrow.down.doc")
                                .font(.callout)
                                .foregroundStyle(isDropTarget ? SSHDeskTheme.accent : Color.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(isDropTarget ? SSHDeskTheme.accent.opacity(0.12) : SSHDeskTheme.accent.opacity(0.045))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8)
                                        .strokeBorder(SSHDeskTheme.accent.opacity(isDropTarget ? 0.8 : 0.32), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                }
                                .onDrop(of: [UTType.fileURL], isTargeted: $isDropTarget, perform: receiveDrop)
                            Text("드롭하면 업로드 준비만 됩니다. 선택한 항목과 원격 위치를 확인한 뒤 ‘업로드하기’를 누르세요.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField("원격 파일 또는 폴더 경로", text: $downloadPath)
                                .textFieldStyle(.roundedBorder)
                            Text("파일/폴더를 저장할 로컬 폴더를 선택합니다")
                                .font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Spacer()
                                Button("파일 다운로드…", systemImage: "doc") { chooseDownloadLocation(recursive: false) }
                                    .disabled(!profile.isReady || isTransferring || downloadPath.isEmpty)
                                Button("폴더 다운로드…", systemImage: "folder") { chooseDownloadLocation(recursive: true) }
                                    .disabled(!profile.isReady || isTransferring || downloadPath.isEmpty)
                            }
                        }
                    }
                    if isTransferring {
                        ProgressView("전송 중…")
                    } else if let transferMessage {
                        Label(transferMessage, systemImage: transferMessage.contains("완료") ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.callout)
                            .foregroundStyle(transferMessage.contains("완료") ? SSHDeskTheme.success : SSHDeskTheme.warning)
                    }
                    Divider()
                    HStack {
                        Text("전송 로그").font(.headline)
                        Spacer()
                        Button("지우기") { transferLogs.removeAll() }
                            .disabled(transferLogs.isEmpty || isTransferring)
                    }
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 5) {
                                if transferLogs.isEmpty {
                                    Text("전송을 시작하면 진행 로그가 여기에 표시됩니다.")
                                        .foregroundColor(SSHDeskTheme.logHint)
                                } else {
                                    ForEach(transferLogs.indices, id: \.self) { index in
                                        Text(transferLogs[index])
                                            .foregroundColor(SSHDeskTheme.logText)
                                            .textSelection(.enabled)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .id(index)
                                    }
                                }
                            }
                            .font(.system(size: 11, design: .monospaced))
                            .padding(10)
                        }
                        .frame(height: 150)
                        .background(SSHDeskTheme.logBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .onChange(of: transferLogs.count) { count in
                            if count > 0 { proxy.scrollTo(count - 1, anchor: .bottom) }
                        }
                    }
                }
                .padding(4)
            }
        }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(28)
        }
        .alert("파일 전송 실패", isPresented: $showingTransferError) {
            Button("확인", role: .cancel) { }
        } message: {
            Text(transferMessage ?? "전송 중 오류가 발생했습니다.")
        }
        .confirmationDialog("이 항목을 업로드할까요?", isPresented: $showingUploadConfirmation, titleVisibility: .visible) {
            Button("업로드 시작", role: .destructive) { confirmUpload() }
            Button("취소", role: .cancel) { }
        } message: {
            Text(uploadConfirmationMessage)
        }
        .onChange(of: profile.id) { _ in
            localUploadPath = ""
            remoteUploadPath = "~/"
            pendingUploadURL = nil
            folderUploadMode = .folder
        }
    }

    private func resetTransferFields() {
        guard !isTransferring else { return }
        transferDirection = .upload
        downloadPath = ""
        localUploadPath = ""
        remoteUploadPath = "~/"
        pendingUploadURL = nil
        folderUploadMode = .folder
        isDropTarget = false
        transferMessage = nil
        transferLogs.removeAll()
        showingTransferError = false
        showingUploadConfirmation = false
    }

    private func connect() {
        do {
            try SSHCommands.openTerminal(for: profile)
        } catch {
            transferMessage = error.localizedDescription
            showingTransferError = true
        }
    }

    private func chooseUploadFile() {
        chooseUpload(isDirectory: false)
    }

    private func chooseUploadFolder() {
        chooseUpload(isDirectory: true)
    }

    private func chooseUpload(isDirectory: Bool) {
        let panel = NSOpenPanel()
        panel.title = isDirectory ? "업로드할 폴더 선택" : "업로드할 파일 선택"
        panel.canChooseFiles = !isDirectory
        panel.canChooseDirectories = isDirectory
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        prepareUpload(url)
    }

    private func prepareUpload(_ url: URL) {
        pendingUploadURL = url
        localUploadPath = url.path
        if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
            folderUploadMode = .folder
        }
        transferMessage = nil
        appendTransferLog("업로드 준비: \(url.lastPathComponent) → \(profile.destination):\(uploadDestinationPath)")
    }

    private func confirmUpload() {
        guard let url = pendingUploadURL, isUploadSelectionReady else { return }
        let needsSecurityScopeRelease = url.startAccessingSecurityScopedResource()
        runUpload(url) {
            if needsSecurityScopeRelease { url.stopAccessingSecurityScopedResource() }
        }
    }

    private func runUpload(_ url: URL, after: (() -> Void)? = nil) {
        transferLogs.removeAll()
        isTransferring = true
        transferMessage = nil
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
        let kind = values?.isDirectory == true ? "폴더" : "파일"
        let contentsOnly = values?.isDirectory == true && folderUploadMode == .contents
        appendTransferLog("\(contentsOnly ? "폴더 안 내용" : kind) 업로드 시작: \(url.lastPathComponent)")
        appendTransferLog("대상: \(profile.destination):\(uploadDestinationPath)")
        SSHCommands.upload(url, to: profile, remotePath: uploadDestinationPath,
                           folderContentsOnly: contentsOnly, onOutput: appendTransferLog) { result in
            after?()
            isTransferring = false
            switch result {
            case .success:
                transferMessage = "업로드가 완료됐습니다."
                appendTransferLog("업로드 완료")
            case .failure(let error):
                transferMessage = error.localizedDescription
                appendTransferLog("실패: \(error.localizedDescription)")
                showingTransferError = true
            }
        }
    }

    private func prepareUploadFromEnteredPath() {
        let enteredPath = localUploadPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let expandedPath = (enteredPath as NSString).expandingTildeInPath
        guard expandedPath.hasPrefix("/") else {
            let message = "절대 경로 또는 ~/로 시작하는 로컬 경로를 입력하세요."
            transferMessage = message
            appendTransferLog("실패: \(message)")
            showingTransferError = true
            return
        }
        let url = URL(fileURLWithPath: expandedPath).standardizedFileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            let message = "로컬 파일 또는 폴더를 찾지 못했습니다: \(expandedPath)"
            transferMessage = message
            appendTransferLog("실패: \(message)")
            showingTransferError = true
            return
        }
        prepareUpload(url)
    }

    private func receiveDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: {
            $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
        }) else { return false }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let url: URL?
            if let value = item as? URL {
                url = value
            } else if let value = item as? NSURL {
                url = value as URL
            } else if let data = item as? Data,
                      let value = String(data: data, encoding: .utf8) {
                if let parsed = URL(string: value), parsed.isFileURL {
                    url = parsed
                } else if value.hasPrefix("/") {
                    url = URL(fileURLWithPath: value)
                } else {
                    url = nil
                }
            } else {
                url = nil
            }

            DispatchQueue.main.async {
                guard let url else {
                    transferMessage = "드롭한 항목의 경로를 읽지 못했습니다."
                    appendTransferLog("실패: 드롭한 항목의 경로를 읽지 못했습니다.")
                    showingTransferError = true
                    return
                }
                prepareUpload(url)
            }
        }
        return true
    }

    private func chooseDownloadLocation(recursive: Bool) {
        let panel = NSOpenPanel()
        panel.title = recursive ? "저장할 로컬 폴더 선택" : "파일을 저장할 로컬 폴더 선택"
        panel.prompt = "여기에 다운로드"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        transferLogs.removeAll()
        isTransferring = true
        transferMessage = nil
        appendTransferLog("\(recursive ? "폴더" : "파일") 다운로드 시작: \(downloadPath)")
        appendTransferLog("로컬 저장 폴더: \(url.path)")
        SSHCommands.download(downloadPath, from: profile, to: url, recursive: recursive, onOutput: appendTransferLog) { result in
            isTransferring = false
            switch result {
            case .success:
                transferMessage = "다운로드가 완료됐습니다."
                appendTransferLog("다운로드 완료")
            case .failure(let error):
                transferMessage = error.localizedDescription
                appendTransferLog("실패: \(error.localizedDescription)")
                showingTransferError = true
            }
        }
    }

    private func appendTransferLog(_ message: String) {
        let time = Date.now.formatted(date: .omitted, time: .standard)
        let rows = message
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: .newlines)
        for row in rows {
            let cleaned = row.replacingOccurrences(of: "\u{1B}", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { continue }
            transferLogs.append("[\(time)] \(cleaned)")
        }
        if transferLogs.count > 500 {
            transferLogs.removeFirst(transferLogs.count - 500)
        }
    }
}

private struct ProfileInfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 120, alignment: .leading)
            Text(value)
                .font(.callout)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct ProfileEditor: View {
    @State private var profile: ConnectionProfile
    let onSave: (ConnectionProfile) -> Void
    let onCancel: () -> Void

    init(profile: ConnectionProfile, onSave: @escaping (ConnectionProfile) -> Void, onCancel: @escaping () -> Void) {
        _profile = State(initialValue: profile)
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(profile.host.isEmpty ? "서버 추가" : "서버 편집").font(.title2.bold())
                Spacer()
            }
            .padding(.bottom, 18)

            Form {
                TextField("표시 이름", text: $profile.name)
                TextField("호스트 이름 또는 IP", text: $profile.host)
                TextField("사용자 이름", text: $profile.username)
                    .textContentType(.username)
                TextField("포트", value: $profile.port, format: .number)
                    .frame(maxWidth: 120)
                Picker("인증 방식", selection: $profile.authenticationMethod) {
                    Text("키 파일 / ssh-agent").tag(SSHAuthenticationMethod.keyFile)
                    Text("비밀번호").tag(SSHAuthenticationMethod.password)
                }
                .pickerStyle(.segmented)
                .onChange(of: profile.authenticationMethod) { method in
                    if method == .password { profile.identityFile = "" }
                }
                if profile.authenticationMethod == .password {
                    Text("비밀번호는 Terminal 또는 보안 입력 창에서 연결할 때마다 입력합니다. 앱은 저장하지 않습니다.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    LabeledContent("개인 키") {
                        HStack {
                            TextField("기본 키 또는 ssh-agent", text: $profile.identityFile)
                                .textFieldStyle(.roundedBorder)
                            Button("선택…") { chooseIdentityFile() }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Text(profile.authenticationMethod == .password
                     ? "비밀번호를 저장하지 않습니다. 연결할 때마다 입력합니다."
                     : "키 파일의 경로만 저장하고 개인 키 내용은 저장하지 않습니다.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("취소", action: onCancel).keyboardShortcut(.cancelAction)
                Button("저장") { onSave(profile) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!profile.isReady)
            }
            .padding(.top, 14)
        }
        .padding(24)
        .frame(width: 540, height: 500)
    }

    private func chooseIdentityFile() {
        let panel = NSOpenPanel()
        panel.title = "SSH 개인 키 선택"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            profile.identityFile = url.path
        }
    }
}
