# 기원 SSH 데스크

macOS SwiftUI app for saved SSH connections and simple SCP file transfers.

## Features

- Save server name, host, username, port, and SSH key path.
- Choose either key file / `ssh-agent` authentication or password authentication for each server. Passwords are requested when connecting and are never saved.
- Open an interactive SSH session in macOS Terminal.
- Upload local files or folders and download remote files or folders with recursive `scp` support. File and folder actions are shown separately in both directions.
- For folder uploads, choose between sending the folder itself and sending only the items inside it. The transfer panel explains exactly where each choice lands on the remote server.
- Prepare an upload by choosing a local file or folder, entering its absolute path or `~/` path, or dragging it onto the upload area; confirm the destination before transfer.
- Set the remote upload location in the transfer panel, with examples for directories (trailing `/`) and file names.
- Show timestamped SCP output and transfer results in a live log panel; logs stay in the current app session and are not written to disk.
- Reset transfer paths, file selections, status, and logs without changing the saved server profile.
- Use native macOS controls with a calm blue accent, rounded information cards, and clear success/error colors.
- Keep saved profiles in `~/Library/Application Support/SSHDesk/profiles.json` with restricted file permissions.
- Use the system OpenSSH configuration and `ssh-agent`; the app does not store passwords or private keys.

## Data flow

- SSH and SCP connections go directly from the Mac to the host selected in the app; the app has no backend, telemetry, or remote sync.
- Uploaded files go to that selected server. Downloaded files go from that server to the local folder selected by the user.
- Transfer logs stay in memory for the current app session.

## Local storage and privacy

Saved server profiles are stored on the Mac at `~/Library/Application Support/SSHDesk/profiles.json`. The file contains each profile's display name, host, username, port, authentication method, and SSH key file path. It does not contain passwords or private key contents. When it creates the profile folder, the app requests owner-only access (`0700`); saved profile files are set to owner-only access (`0600`).

Publishing this path in the README is safe: `~` stands for the current Mac user's home folder, and the path does not reveal an actual account name, server address, or key contents. Do not publish `profiles.json` itself, since it contains connection details and the local paths to key files. The repository ignores `profiles.json` and common private-key file names.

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

The macOS build job has read-only repository access and does not persist checkout credentials. A separate Linux publishing job is the only job with `contents: write`; it also does not persist checkout credentials, and only its final push step receives the token as an environment variable. The publishing job does not run the project build script. The workflow runs for `main` changes and manual runs on `main`, not for pull requests. GitHub Actions dependencies are pinned to specific commit IDs.

### Build from source

This requires Xcode Command Line Tools and macOS 13 or newer:

```sh
./scripts/package-macos.sh
open "dist/기원 SSH 데스크.app"
```

The first SSH connection asks you to confirm the server's host-key fingerprint. Terminal connections show this prompt in Terminal; SCP connections use a macOS confirmation dialog. Password authentication prompts in Terminal for SSH and a secure macOS dialog for SCP. Passwords are not saved. Key passphrases are handled by `ssh-agent` or macOS's SSH tooling.
