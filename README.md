<p align="center">
  <img src="macos/Resources/AppIcon-light.png" width="140" alt="Claudinho icon">
</p>

<h1 align="center">Claudinho</h1>

<p align="center">
  A tiny pixel Claude that lives in your menu bar and shows, live, what Claude Code is doing.<br>
  On MacBooks with a Touch Bar, it can take over the Touch Bar too.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-D97757" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-1F1C1A" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Windows%20%26%20Linux-beta-6B645C" alt="Windows and Linux: beta">
  <br>
  <b>English</b> · <a href="README.pt-BR.md">Português</a>
</p>

<p align="center">
  <img src="docs/images/claudinho-en.gif" width="640" alt="Claudinho going through its states: Ready, Pondering, Allow?, Done!">
</p>

> **Unofficial fan project.** Claudinho is not made by, affiliated with, or endorsed by Anthropic.
> "Claude" and "Claude Code" are trademarks of Anthropic.

| Version | Folder | Status |
|---|---|---|
| **macOS** (menu bar, Touch Bar as an extra) | [`macos/`](macos) | stable |
| **Windows and Linux** (system tray) | [`windows-linux/`](windows-linux) | beta, needs testers |

---

## Contents

- [What it is](#what-it-is)
- [Features](#features)
- [Screenshots](#screenshots)
- [Install](#install)
- [First launch and permissions](#first-launch-and-permissions)
- [What the installer changes](#what-the-installer-changes)
- [How to use it](#how-to-use-it)
- [Settings and language](#settings-and-language)
- [Birthdays](#birthdays)
- [Special days](#special-days)
- [Achievements, levels and XP](#achievements-levels-and-xp)
- [How it works](#how-it-works)
- [Project structure](#project-structure)
- [Development](#development)
- [Uninstall](#uninstall)
- [Troubleshooting](#troubleshooting)
- [Privacy](#privacy)
- [Windows and Linux](#windows-and-linux)
- [Credits and license](#credits-and-license)

## What it is

**Claudinho** ("little Claude" in Portuguese) is a pixel-art mascot that reacts to Claude Code in real time. It hammers away at little bricks while Claude works, shrugs when it needs your permission, and celebrates with confetti when it's done. It also dozes off when things are quiet, and even dances to your music.

It shows up:

- **in the menu bar**, animated, with a translucent panel when you click it (with Allow / Deny);
- **in an optional floating strip** above your windows;
- **in its own window**, with stats, achievements, a wardrobe, birthdays and settings;
- **on the Touch Bar** (on MacBooks that have one), taking up the whole bar, with brightness, media and volume next to it.

It speaks **English and Portuguese**, following your system language (or the one you pick).

## Features

### Menu bar and external displays

- **Animated Claudinho** in the menu bar, with the status written next to it when the Touch Bar isn't in view.
- **Click**: a translucent panel with Claudinho and the status (+ Allow / Deny when Claude asks).
- **📌 Pin**: the panel stays open and can be dragged anywhere.
- **Double-click Claudinho**: brings up the session's app (even if it's minimized).
- **Floating strip**, optional, above your windows.
- **Automatic**: notices when the Mac is closed (built-in display off) or has no Touch Bar.

### On the Touch Bar (MacBooks with a Touch Bar)

Turn it on or off in **Settings ▸ Touch Bar ▸ Show on Touch Bar**.

<p><img src="docs/images/touchbar-working-en.png" alt="Touch Bar: Claudinho working, with the command running and brightness, media and volume buttons"></p>
<p><img src="docs/images/touchbar-ask-en.png" alt="Touch Bar: a permission request with Allow, Deny and View"></p>

| | |
|---|---|
| **Live status** | Ready, Working (with words like *Pondering*, *Clauding*…), Needs you, Done! |
| **What's running** | Shows the command (`$ npm test`), the file (`Editing main.swift`), the search, the site… |
| **Reply preview** | On "Done!", the first sentence of Claude's last reply |
| **Allow / Deny / View** | Answer permission requests right on the Touch Bar |
| **System controls** | Brightness, media (⏮ ⏯ ⏭) and volume (🔇 🔉 🔊), with hold-to-repeat and the native macOS on-screen indicator |
| **Dynamic buttons** | Buttons shrink or grow so Claudinho's text always fits |
| **One Claudinho per session** | With 2+ sessions in action, each gets its own little mascot; tap one to jump to it |
| **Usage bar** | A thin line with your plan's 5-hour limit usage |
| **Details** | Tap Claudinho: model, context, plan usage and session (tap again to go back) |

### Personality

- **5 dances** (Sway, Robot, Jumping jacks, Moonwalk, Disco): tap Claudinho 5 times quickly; tap again during the dance to switch.
- **Surprises**: every now and then, while idle, he gets up to something.
- **Naps** with "zzz" after a while without activity.
- **Coffee and lunch** reminders at 10am, noon and 3pm.
- **Battery**: breaks a sweat on low battery and "eats a lightning bolt" when you plug in.
- **Facepalm** when a command fails.
- **Pet mood (Tamagotchi)**: your prompts feed Claudinho; go a day without them and he misses you.
- **Weather**: umbrella in the rain, sunglasses in strong sun, a scarf in the cold.
- **Music**: dances to Spotify or Apple Music and shows the song name.
- **Costumes on special days**: Santa hat at Christmas, witch hat on Halloween, party hat on birthdays…

### In the app window

- **Home**: level and XP, streak 🔥, mood and energy, prompts, commands, hours Claude worked, a 12-month usage calendar, your week, the next special day, and a button to share an image of your progress.
- **Animations**: every animation playing live, with a "Show on Claudinho" button.
- **Wardrobe**: cap, beanie, headphones, little flower, sunglasses, nerd glasses, scarf and bow tie, unlocked by levels and achievements.
- **Birthdays**: add, edit and remove.
- **Achievements**: 38 achievements, with the date you unlocked each one.
- **Settings**: language, and an on/off switch for every behavior.

## Screenshots

Example data (not a real account):

| | |
|---|---|
| <img src="docs/images/window-home-en.png" alt="Home: level, stats, 12-month usage calendar"> | <img src="docs/images/window-achievements-en.png" alt="Achievements"> |
| <img src="docs/images/window-wardrobe-en.png" alt="Wardrobe"> | <img src="docs/images/window-animations-en.png" alt="Animations gallery"> |

## Install

Requirements: **macOS 13 (Ventura) or newer**, Apple silicon or Intel, and **Claude Code** (the CLI, the Claude desktop app or IDE extensions: the hooks work in all of them). The Touch Bar is optional.

### Download (easiest)

1. Download `Claudinho-<version>-macOS.zip` from the [latest release](https://github.com/danielferrazs/menubar-claudinho/releases/latest) and unzip it.
2. Open Terminal in the unzipped folder and run:

   ```bash
   ./install.sh
   ```

   (To open it at login, turn on **Open at login** in the app's Settings.)

3. Claudinho isn't notarized by Apple (that needs a paid developer account), so the first time macOS may say it can't verify the developer. Open **System Settings ▸ Privacy & Security**, scroll down and click **Open Anyway**.

### From the source code

Needs Swift (Xcode or the Command Line Tools: `xcode-select --install`).

```bash
git clone https://github.com/danielferrazs/menubar-claudinho.git
cd menubar-claudinho/macos
./install.sh
```

> Once installed, the app doesn't need the downloaded folder anymore. To update, run `./install.sh` again from a newer version.

### Recommended Touch Bar setup (only if you'll use the Touch Bar)

So Claudinho is always visible on the Touch Bar (without holding `fn`):

**System Settings ▸ Keyboard ▸ Touch Bar Settings…**

- **Touch Bar shows:** App Controls
- **Show Control Strip:** off
- **Press and hold fn key to:** Show Expanded Control Strip

Or in Terminal:

```bash
defaults write com.apple.touchbar.agent PresentationModeGlobal -string app
defaults write com.apple.touchbar.agent PresentationModeFnModes -dict app fullControlStrip
killall ControlStrip
```

## First launch and permissions

| Permission | What for | When it's asked |
|---|---|---|
| **Accessibility** | Brightness and volume with the native macOS indicator; bringing back minimized windows | When the app opens |
| **Automation (Spotify / Music)** | Knowing which song is playing | The first time something plays |

Turn them on in **System Settings ▸ Privacy & Security**. Both are optional: without them, Claudinho still shows Claude Code's status.

### Stable signature (if you build from source)

macOS ties permissions to the app's signature. With a temporary (*ad-hoc*) signature, **every rebuild makes macOS "forget" the permissions**. To avoid that, create a local signing certificate once:

```bash
cat > /tmp/tbc-cert.cnf <<'EOF'
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = Touchbar Claude Local
[ ext ]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF
cd /tmp
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -keyout tbc-key.pem -out tbc-cert.pem -days 3650 -config tbc-cert.cnf
PASS=$(/usr/bin/openssl rand -hex 12)
/usr/bin/openssl pkcs12 -export -inkey tbc-key.pem -in tbc-cert.pem -name "Touchbar Claude Local" -out tbc.p12 -passout pass:$PASS
security import tbc.p12 -k ~/Library/Keychains/login.keychain-db -P "$PASS" -T /usr/bin/codesign
rm -f tbc-key.pem tbc.p12 tbc-cert.pem tbc-cert.cnf
```

`build.sh` uses that certificate automatically when it exists (and falls back to *ad-hoc* when it doesn't). The certificate stays on your Mac.

## What the installer changes

Before you run it, here is everything `install.sh` touches:

1. Copies the app to `~/Applications/Claudinho.app` (so Spotlight, Raycast and Launchpad find it).
2. Copies two small shell scripts (the hooks) to `~/.claude/claudebar/`.
3. Adds those hooks, and a status line if you don't have one, to `~/.claude/settings.json`, after saving a backup at `settings.json.claudebar-backup`. Your other settings are left alone.
4. To open Claudinho at login, turn on **Open at login** in the app's Settings.

The hooks only write small status files. They print nothing, except the answer to a permission request when you tap **Allow** or **Deny**. If you don't answer within 25 seconds, or tap **View**, Claude Code asks you as usual. `./install.sh --uninstall` undoes all of it.

## How to use it

| Gesture | Where | What it does |
|---|---|---|
| Click | Menu bar Claudinho | Opens / closes the panel |
| Right-click | Menu bar Claudinho | Menu (open the app, previews, quit…) |
| Double-click | Claudinho in the panel / strip | Brings up the session's app (even minimized) |
| 📌 | Panel corner (appears when the pointer is near) | Pins the panel; once pinned, you can drag it |
| Tap | Claudinho on the Touch Bar | Switches between Claudinho and the details (model, context, plan usage and session) |
| Double tap | Claudinho on the Touch Bar | Jumps to the Claude session |
| 5 quick taps | Claudinho (Touch Bar or panel) | Dance 🕺 (tap again to switch dances) |
| Tap | A session's little mascot | Jumps to that session |
| ⌘O | Menu | Opens the app window |

## Settings and language

- **Language**: Automatic (follows macOS), Português or English. It switches right away.
- **Menu bar**: allow/deny from Claudinho, status text in the menu bar and the floating strip (Automatic / Always / Never).
- **Touch Bar** (only on Macs with a Touch Bar): show on Touch Bar, keep on Touch Bar, one Claudinho per session, plan usage bar.
- **Personality**: dance on special days, coffee and lunch, naps, battery, facepalm, surprises, pet mood, dancing to music.
- **Weather**: on/off and your city ("City" or "City, State").

## Birthdays

They're kept in `~/.claude/claudebar/aniversarios.txt`, on your Mac only. Edit them in the app (**Birthdays**) or right in the file:

```text
# DD/MM Name, relation        (relation is optional; day first, then month)
# DD/MM/YYYY Name             (with the year, it shows the age)
# "me" as the name = your own birthday
15/08 Carlos, cousin
03/04/1990 Fernanda
09/03 me
```

On the day, Claudinho puts on a party hat and dances every now and then with a message.

## Special days

The **texts** follow the app language. **Which days** show up depends on your Mac's region:

- **Everywhere**: New Year, Women's Day, Claude's birthday (Pi Day), April Fools', Earth Day, May the 4th, Towel Day, Mother's Day, Easter, Sysadmin Day, Programmer's Day, Halloween, Black Friday, Christmas, New Year's Eve…
- **Outside Brazil**: Valentine's Day (Feb 14), St. Patrick's Day, International Coffee Day, Father's Day in June. **In the US** also Independence Day and Thanksgiving.
- **In Brazil**: Carnival, Festa Junina, national holidays, Dia dos Namorados (June 12), Father's Day in August, Children's Day and more.

Several come with a costume. See them all in [`macos/Sources/Holidays.swift`](macos/Sources/Holidays.swift).

## Achievements, levels and XP

- **XP** = prompts × 10 + commands × 2 + days of use × 25 + achievements × 50.
- **Level** *n* starts at 100·(*n*−1)² XP (Rookie → Apprentice → Partner → Veteran → Master → Legend).
- **38 achievements** for volume, streaks, intensity, levels, projects, special days and Claudinho himself.

Stats come from Claude Code's own history in `~/.claude/projects`, so they count from your very first session.

## How it works

```
Claude Code ──hooks──▶ ~/.claude/claudebar/  ◀──reads── Claudinho.app
                        sessions/   each session's state
                        activity/   command / file in use
                        errors/     last command that failed
                        requests/   permission requests (and answers/)
                        meta/       transcript, folder and app of each session
                        status/     status line data (plan usage)
```

- **Hooks** (`macos/hooks/claudebar-hook.sh`): `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `Notification`, `Stop`, `StopFailure`, `SessionEnd`.
- **Allow / Deny**: the hook waits up to 25 s for a tap on the Touch Bar (or in the panel). With no answer, or after tapping "View", Claude's usual prompt carries on.
- **Status line** (`macos/hooks/claudebar-statusline.sh`): saves plan-usage data and prints nothing.
- **Touch Bar**: uses the private `DFRFoundation` API (the same one apps like Pock use) to take over the whole bar.
- **Brightness, volume and media**: simulated system keys (with Accessibility), or private APIs (`DisplayServices`, `CoreAudio`, `MediaRemote`) as a fallback.
- **Drawing**: Claudinho is made only of rectangles, drawn every frame (`macos/Sources/Mascot.swift`).
- **Usage limit reached**: the `StopFailure` hook (`rate_limit` error) tells the app, which shows when you'll be back.

## Project structure

```
macos/                  Mac version
  Sources/
    main.swift          status model, Touch Bar, app delegate, menu
    Mascot.swift        Claudinho's drawing and animations
    Controls.swift      brightness, media, volume and Allow / Deny buttons
    Details.swift       transcript reading and the details view
    Holidays.swift      special days and birthdays
    Stats.swift         stats and achievements
    Pet.swift           XP, levels, mood and wardrobe
    World.swift         weather (Open-Meteo) and music (Spotify / Music)
    Extras.swift        settings, language, battery, errors
    MenuBar.swift       menu bar, panel and floating strip
    AppWindow.swift     app window (SwiftUI)
    Animations.swift    animation gallery
  hooks/                Claude Code hooks
  Resources/            icons (light and dark)
  build.sh              builds and signs the app
  install.sh            installs / uninstalls
  release.sh            makes the downloadable package
windows-linux/          Windows and Linux version (Tauri): see its README
docs/images/            README images
```

## Development

```bash
cd macos
./build.sh             # just builds, into build/Claudinho.app
./install.sh           # builds, copies to ~/Applications and relaunches
./release.sh           # universal (Apple silicon + Intel) package in build/
```

After changing the hooks, copy them again:

```bash
cp hooks/*.sh ~/.claude/claudebar/
```

Previews without waiting for the right moment: Claudinho's menu ▸ **Animation preview**, or the **Animations** section in the app.

Issues and pull requests are welcome, in English or Portuguese.

## Uninstall

From the source folder or the downloaded package:

```bash
./install.sh --uninstall
```

It removes the hooks from `settings.json`, the login item, the app in `~/Applications` and the files in `~/.claude/claudebar/`. Your birthdays list is kept at `~/.claude/aniversarios-touchbar-claude.txt`.

To put the Touch Bar back to the expanded Control Strip:

```bash
defaults write com.apple.touchbar.agent PresentationModeGlobal -string fullControlStrip
killall ControlStrip
```

## Troubleshooting

| Problem | Fix |
|---|---|
| macOS says it can't verify the developer | **System Settings ▸ Privacy & Security ▸ Open Anyway** (see [Install](#install)). |
| Claudinho only shows on the Touch Bar while holding `fn` | Set the Touch Bar to "App Controls" (see [Recommended Touch Bar setup](#recommended-touch-bar-setup-only-if-youll-use-the-touch-bar)). |
| Brightness / volume with the old indicator, or no repeat when holding | The Accessibility permission is missing, or it was dropped by a rebuild: use a [stable signature](#stable-signature-if-you-build-from-source) and turn it back on. |
| The song doesn't show | Allow Claudinho in Privacy & Security ▸ Automation ▸ Spotify / Music. |
| The weather doesn't show | Settings ▸ Weather: type your city and click Save; the line below shows the result. |
| The Touch Bar buttons disappeared | It ran out of room; restart the app. |
| Allow / Deny doesn't show up | Check that the `PermissionRequest` hook is in `~/.claude/settings.json` (run `install.sh` again). |

## Privacy

- Everything stays **on your Mac**, in `~/.claude/claudebar/` and the app's preferences. No analytics, no accounts.
- The only thing sent to the internet is your **city name** (and its coordinates) to [Open-Meteo](https://open-meteo.com), and only if you set up the weather.
- The commands Claude runs show up in the panel and on the Touch Bar: keep that in mind when sharing your screen.

## Windows and Linux

In [`windows-linux/`](windows-linux), built with [Tauri](https://tauri.app): animated Claudinho in the system tray, a panel and strip with Allow / Deny, the app window (stats, achievements, wardrobe, birthdays, settings) and the whole personality. **It's a beta and still needs testing on those systems**, so reports are very welcome.

To install it, open Claude Code in the repository and ask *"build and install Claudinho from the windows-linux folder"*: [`windows-linux/CLAUDE.md`](windows-linux/CLAUDE.md) has the step-by-step. See also [its README](windows-linux/README.md).

## Credits and license

Claudinho grew out of [touchbar-claude](https://github.com/nokzon/touchbar-claude) by nokzon (Janelle Tan), who created the original Touch Bar mascot. Claudinho adds the menu bar, the app window, system controls, the personality, stats, the Windows/Linux version and the English/Portuguese translation. Thank you!

Released under the [MIT License](LICENSE), which keeps the original project's copyright notice.

Not affiliated with Anthropic. "Claude" and "Claude Code" are trademarks of Anthropic.
