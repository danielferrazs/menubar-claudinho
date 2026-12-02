# Claudinho (Windows and Linux) — instructions for Claude

This is the **Claudinho** app for Windows and Linux (Tauri: Rust core in `src-tauri/`, HTML/JS interface in `src/`).
When the person asks to **install, build, compile or test Claudinho**, follow this guide.
Talk to the person **in their own language** (the language they write to you in), not in a fixed one.

> On **macOS**, don't use this folder: the Mac version is in `../macos` (run `cd ../macos && ./install.sh`).

## 1. Find out the system

- Windows: PowerShell (`$env:OS` = `Windows_NT`).
- Linux: check the distro in `/etc/os-release` and whether the session is X11 or Wayland (`echo $XDG_SESSION_TYPE`).

## 2. Prerequisites (install only what's missing; check first with `--version`)

Ask the person for confirmation before installing programs on their computer.

### Windows

1. **Microsoft C++ Build Tools** (Rust's compiler on Windows), with "Desktop development with C++":
   ```powershell
   winget install --id Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
   ```
   (The installer may ask to accept Microsoft's license: the person is the one who accepts it.)
2. **WebView2**: already part of an up-to-date Windows 10/11. If missing: `winget install --id Microsoft.EdgeWebView2Runtime`.
3. **Rust**: `winget install --id Rustlang.Rustup` and then `rustup default stable-msvc`.
4. **Node.js**: `winget install --id OpenJS.NodeJS.LTS`.
5. Close and reopen the terminal (so PATH updates) and check: `rustc --version`, `cargo --version`, `node --version`.

### Linux (Debian/Ubuntu; on other distros, the equivalent packages)

```bash
sudo apt update
sudo apt install -y build-essential curl wget file libwebkit2gtk-4.1-dev libxdo-dev libssl-dev \
  libayatana-appindicator3-dev librsvg2-dev
# optional: double-click (X11) and music
sudo apt install -y wmctrl playerctl
# Rust and Node, if missing
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y && . "$HOME/.cargo/env"
sudo apt install -y nodejs npm     # or Node LTS via nvm, if the distro's is too old (needs ≥ 18)
```

Fedora: `sudo dnf install webkit2gtk4.1-devel openssl-devel libappindicator-gtk3-devel librsvg2-devel wmctrl playerctl` and the "C Development Tools and Libraries" group.
Arch: `sudo pacman -S webkit2gtk-4.1 base-devel openssl libappindicator-gtk3 librsvg wmctrl playerctl`.

## 3. Build the installer

Inside this folder (`windows-linux/`):

```bash
npm install
npx tauri build
```

The first time takes a while (5–15 min). The result goes to `src-tauri/target/release/bundle/`:

- **Windows:** `nsis/Claudinho_*_x64-setup.exe` (recommended) or `msi/*.msi`.
- **Linux:** `deb/*.deb` and `appimage/*.AppImage` (and `rpm/` on rpm distros).

If it fails, read the message, fix the missing prerequisite and run it again. Common errors:
- `link.exe not found` / `MSVC` → the C++ Build Tools are missing (Windows step 1), or the terminal wasn't reopened.
- `webkit2gtk` / `pkg-config` / `openssl` → Linux development packages are missing.
- `appimage` failing on Linux → the `.deb` is enough; or run `npx tauri build --bundles deb`.

## 4. Install and connect

- **Windows:** run the `setup.exe`. Since the app isn't signed, Windows may warn: the person clicks **More info ▸ Run anyway**.
- **Linux:** `sudo apt install ./src-tauri/target/release/bundle/deb/Claudinho_*.deb` (or `chmod +x` the `.AppImage` and run it).

Then:
1. Open **Claudinho**: it shows up in the **system tray** (on GNOME/Ubuntu, the *AppIndicator* extension must be on; Ubuntu ships with it).
2. Connect it to Claude Code: tray menu (right-click) ▸ **Connect to Claude Code**.
   Or from the terminal, with the installed executable: `claudinho install` (Linux, after the `.deb`) or, on Windows,
   `& "$env:LOCALAPPDATA\Claudinho\claudinho.exe" install` (the `setup.exe` installer installs for the current user only, in that folder).
   This adds the hooks to `~/.claude/settings.json` (with a backup in `settings.json.claudinho-backup`).
3. Optional: tray menu ▸ **Start with the system**.

The app speaks English or Portuguese. By default it follows the system language; the person can change it in **Open Claudinho… ▸ Settings ▸ Language**. (Menu names above are the English ones; in Portuguese they read "Conectar ao Claude Code", "Iniciar com o sistema", "Abrir Claudinho…".)

## 5. Check that it works

- Send a prompt in Claude Code: the tray Claudinho should hammer away ("Working") and celebrate at the end ("Done!").
- Click the tray icon: the panel opens. Double-click Claudinho in the panel to bring up the session window; five clicks and he dances.
- Tray menu ▸ **Open Claudinho…**: the window with stats, achievements, wardrobe, birthdays and settings.
- A permission request from Claude shows **Allow / Deny / View** in the panel.

Ask the person to note down what didn't work (icon, panel, position, Allow/Deny, CPU usage) so it can be reported.

## For development

- Run without installing: `npx tauri build --debug --no-bundle` and open `src-tauri/target/debug/claudinho`.
- Core tests: `cd src-tauri && cargo test`.
- Contract between core, drawing and window: `docs/CONTRATO.md`. Reference behaviour: the Mac version in `../macos/Sources`.
- Every user-facing text exists in Portuguese and English: `lang::t("…", "…")` in Rust, `L("…", "…")` (`src/i18n.js`) in the interface.
- Remove the hooks: `claudinho uninstall`.
