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

### Get the ready-to-open app with `git pull`

Every push to `main` builds a macOS app bundle and publishes it back to the repository. After the **Build macOS app** workflow finishes successfully, run this in the repository folder on your Mac:

```sh
git pull
open "dist/기원 SSH 데스크.app"
```

You can also open `dist/기원 SSH 데스크.app` in Finder. If you run `git pull` before the workflow finishes, run it once more after the workflow succeeds. Git keeps previous app versions in its history, so the repository grows as new app builds are published.

The workflow also keeps a downloadable `기원-SSH-데스크-macOS` artifact under **GitHub → Actions → Build macOS app → latest successful run**.

The app is built for Apple Silicon Macs and is not notarized. macOS may ask you to confirm the first launch; use **Open** from the app's Finder context menu if Gatekeeper blocks it.

### Build from source

This requires Xcode Command Line Tools and macOS 13 or newer:

```sh
./scripts/package-macos.sh
open "dist/기원 SSH 데스크.app"
```

The first SSH connection may prompt for host-key confirmation in Terminal. Key passphrases are handled by `ssh-agent` or macOS's SSH tooling. SCP runs in batch mode and expects key or agent authentication.
