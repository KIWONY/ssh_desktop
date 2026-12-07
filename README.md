# 기원 SSH 데스크

macOS SwiftUI app for saved SSH connections and simple SCP file transfers.

## Features

- Save server name, host, username, port, SSH key path, and default upload folder.
- Open an interactive SSH session in macOS Terminal.
- Upload local files or folders and download remote files or folders with recursive `scp` support. File and folder actions are shown separately in both directions.
- Upload a local file or folder by choosing it, entering an absolute path or `~/` path, or dragging it onto the upload area.
- Show timestamped SCP output and transfer results in a live log panel; logs stay in the current app session and are not written to disk.
- Use native macOS controls with a calm blue accent, rounded information cards, and clear success/error colors.
- Keep saved profiles in `~/Library/Application Support/SSHDesk/profiles.json` with restricted file permissions.
- Use the system OpenSSH configuration and `ssh-agent`; the app does not store passwords or private keys.

## Data flow

- SSH and SCP connections go directly from the Mac to the host selected in the app; the app has no backend, telemetry, or remote sync.
- Uploaded files go to that selected server. Downloaded files go from that server to the local folder selected by the user.
- Profiles stay in the Mac's Application Support folder, and transfer logs stay in memory for the current app session.

## Build on macOS

Requires Xcode Command Line Tools and macOS 13 or newer:

```sh
./scripts/package-macos.sh
open "dist/기원 SSH 데스크.app"
```

The first SSH connection may prompt for host-key confirmation in Terminal. Key passphrases are handled by `ssh-agent` or macOS's SSH tooling. SCP runs in batch mode and expects key or agent authentication.
