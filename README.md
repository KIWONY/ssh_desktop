# 기원 SSH 데스크

macOS SwiftUI app for saved SSH connections and simple SCP file transfers.

## Features

- Save server name, host, username, port, and SSH key path.
- Open an interactive SSH session in macOS Terminal.
- Upload local files or folders and download remote files or folders with recursive `scp` support. File and folder actions are shown separately in both directions.
- For folder uploads, choose between sending the folder itself and sending only the items inside it. The transfer panel explains exactly where each choice lands on the remote server.
- Prepare an upload by choosing a local file or folder, entering its absolute path or `~/` path, or dragging it onto the upload area; confirm the destination before transfer.
- Set the remote upload location in the transfer panel, with examples for directories (trailing `/`) and file names.
- Show timestamped SCP output and transfer results in a live log panel; logs stay in the current app session and are not written to disk.
- Use native macOS controls with a calm blue accent, rounded information cards, and clear success/error colors.
- Keep saved profiles in `~/Library/Application Support/SSHDesk/profiles.json` with restricted file permissions.
- Use the system OpenSSH configuration and `ssh-agent`; the app does not store passwords or private keys.

## Data flow

- SSH and SCP connections go directly from the Mac to the host selected in the app; the app has no backend, telemetry, or remote sync.
- Uploaded files go to that selected server. Downloaded files go from that server to the local folder selected by the user.
- Profiles stay in the Mac's Application Support folder, and transfer logs stay in memory for the current app session.

## Build on macOS

### Download the ready-to-open app

Every push to `main` builds a macOS app bundle automatically. In GitHub, open **Actions → Build macOS app → latest successful run**, then download the `기원-SSH-데스크-macOS` artifact, unzip it, and open `기원 SSH 데스크.app`.

The artifact is not notarized. macOS may ask you to confirm the first launch; use **Open** from the app's Finder context menu if Gatekeeper blocks it.

### Build from source

This requires Xcode Command Line Tools and macOS 13 or newer:

```sh
./scripts/package-macos.sh
open "dist/기원 SSH 데스크.app"
```

The first SSH connection may prompt for host-key confirmation in Terminal. Key passphrases are handled by `ssh-agent` or macOS's SSH tooling. SCP runs in batch mode and expects key or agent authentication.
