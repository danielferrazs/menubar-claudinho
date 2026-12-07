#!/bin/sh
# Installs Claudinho (building it first when run from the source code), the Claude Code hooks,
# and (optionally) starts it at login.
#   ./install.sh            build + hooks + launch
#   ./install.sh --uninstall
set -e
cd "$(dirname "$0")"
HOOK_DIR="$HOME/.claude/claudebar"
SETTINGS="$HOME/.claude/settings.json"
AGENT="$HOME/Library/LaunchAgents/com.touchbarclaude.app.plist"
# Installed in your Applications folder, so Spotlight, Raycast and Launchpad find it.
APPS="$HOME/Applications"
INSTALLED="$APPS/Claudinho.app"

if [ "$1" = "--uninstall" ]; then
  python3 - "$SETTINGS" remove <<'PY'
import json, sys
p = sys.argv[1]
s = json.load(open(p))
hooks = s.get("hooks", {})
for ev in list(hooks):
    hooks[ev] = [g for g in hooks[ev] if not any("claudebar-hook" in h.get("command", "") for h in g.get("hooks", []))]
    if not hooks[ev]: del hooks[ev]
if not hooks: s.pop("hooks", None)
if "claudebar" in s.get("statusLine", {}).get("command", ""): s.pop("statusLine")
json.dump(s, open(p, "w"), indent=2)
PY
  launchctl unload "$AGENT" 2>/dev/null || true
  rm -f "$AGENT"
  # The watcher of "Abrir e fechar com o Claude", if it was turned on.
  launchctl bootout "gui/$(id -u)/com.touchbarclaude.watcher" 2>/dev/null || true
  rm -f "$HOME/Library/LaunchAgents/com.touchbarclaude.watcher.plist"
  pkill -x Claudinho || true; pkill -x TouchbarClaude || true
  rm -rf "$INSTALLED"
  # Keep your birthdays list; remove everything else the app and hooks wrote.
  if [ -f "$HOOK_DIR/aniversarios.txt" ]; then
    cp "$HOOK_DIR/aniversarios.txt" "$HOME/.claude/aniversarios-touchbar-claude.txt"
    echo "Your birthdays list was kept at ~/.claude/aniversarios-touchbar-claude.txt"
  fi
  rm -rf "$HOOK_DIR"
  echo "Claudinho removed."
  exit 0
fi

# From the downloaded package, the app is already here; from the source code, build it.
if [ -d "Claudinho.app" ]; then
  SRC_APP="Claudinho.app"
else
  ./build.sh
  SRC_APP="build/Claudinho.app"
fi
pkill -x Claudinho 2>/dev/null || true; pkill -x TouchbarClaude 2>/dev/null || true
mkdir -p "$APPS"
rm -rf "$INSTALLED"
ditto "$SRC_APP" "$INSTALLED"
echo "Installed $INSTALLED"
mkdir -p "$HOOK_DIR"
cp hooks/claudebar-hook.sh "$HOOK_DIR/claudebar-hook.sh"
chmod +x "$HOOK_DIR/claudebar-hook.sh"
cp hooks/claudebar-statusline.sh "$HOOK_DIR/claudebar-statusline.sh"
chmod +x "$HOOK_DIR/claudebar-statusline.sh"

[ -f "$SETTINGS" ] && cp "$SETTINGS" "$SETTINGS.claudebar-backup"
python3 - "$SETTINGS" <<'PY'
import json, os, sys
p = sys.argv[1]
s = json.load(open(p)) if os.path.exists(p) else {}
cmd = lambda st: '"$HOME/.claude/claudebar/claudebar-hook.sh" ' + st
wanted = [
    ("SessionStart", None, "idle"),
    ("UserPromptSubmit", None, "working"),
    ("PreToolUse", "*", "working"),
    ("PostToolUse", "*", "working"),
    ("Notification", "permission_prompt", "waiting"),
    ("PostToolUseFailure", "*", "working"),
    ("PermissionRequest", "*", "waiting"),
    ("StopFailure", None, "idle"),
    ("Stop", None, "done"),
    ("SessionEnd", None, "end"),
]
hooks = s.setdefault("hooks", {})
for ev, matcher, st in wanted:
    groups = [g for g in hooks.get(ev, []) if not any("claudebar-hook" in h.get("command", "") for h in g.get("hooks", []))]
    # PermissionRequest waits up to 25 s for a tap on the Touch Bar.
    g = {"hooks": [{"type": "command", "command": cmd(st), "timeout": 30 if ev == "PermissionRequest" else 5}]}
    if matcher: g = {"matcher": matcher, **g}
    groups.append(g)
    hooks[ev] = groups
# Status line: only claim it if you don't already have one (it prints nothing).
if "statusLine" not in s:
    s["statusLine"] = {"type": "command", "command": '"$HOME/.claude/claudebar/claudebar-statusline.sh"'}
elif "claudebar" not in s["statusLine"].get("command", ""):
    print("You already have a statusLine, so plan usage % won't be shown on the Touch Bar.")
json.dump(s, open(p, "w"), indent=2)
print("Hooks installed in", p)
PY

# "Open at login" now lives in the app (Settings). Remove the old LaunchAgent from earlier versions.
if [ -f "$AGENT" ]; then
  launchctl bootout "gui/$(id -u)" "$AGENT" 2>/dev/null || true
  rm -f "$AGENT"
fi
[ "$1" = "--login" ] && echo "Turn on 'Open at login' in Claudinho's Settings."

pkill -x Claudinho 2>/dev/null || true; pkill -x TouchbarClaude 2>/dev/null || true
sleep 0.5
rm -rf "build/Touchbar Claude.app"   # the old name
open "$INSTALLED"
echo "Claudinho is running. Look at your menu bar (and Touch Bar)."
