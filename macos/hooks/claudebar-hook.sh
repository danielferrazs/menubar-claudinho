#!/bin/sh
# Claudinho hook: records what each Claude Code session is doing.
# Usage (from Claude Code hooks): claudebar-hook.sh idle|working|waiting|done|end
# Writes ~/.claude/claudebar/sessions/<session_id> as: state since workStart updated tool
# Must stay silent on stdout (UserPromptSubmit output would be added to the prompt), except for
# the PermissionRequest decision JSON when you allow / deny on the Touch Bar.

state="$1"
dir="$HOME/.claude/claudebar/sessions"
mkdir -p "$dir" 2>/dev/null

input=$(cat)
field() { printf '%s' "$input" | plutil -extract "$1" raw -o - - 2>/dev/null || true; }
sid=$(field session_id)
case "$sid" in *"Could not extract"*) sid="" ;; esac
tool=$(field tool_name)
case "$tool" in *"Could not extract"*) tool="" ;; esac
tool=$(printf '%s' "$tool" | tr -cd 'A-Za-z0-9_.-')
[ -z "$sid" ] && sid=default
sid=$(printf '%s' "$sid" | tr -cd 'A-Za-z0-9_-')
f="$dir/$sid"

# Remember where this session's transcript lives (the app reads model + token usage from it).
meta="$HOME/.claude/claudebar/meta"
transcript=$(field transcript_path); case "$transcript" in *"Could not extract"*) transcript="" ;; esac
cwd=$(field cwd); case "$cwd" in *"Could not extract"*) cwd="" ;; esac
if [ -n "$transcript" ] && [ "$state" != "end" ]; then
  mkdir -p "$meta" 2>/dev/null
  # Lines 3-4: the app hosting this session (so tapping the bar can bring it forward).
  # Worked out once per session: bundle id the app passed down, and our ancestor pids.
  app=""; chain=""
  if [ -f "$meta/$sid" ]; then
    app=$(sed -n 3p "$meta/$sid"); chain=$(sed -n 4p "$meta/$sid")
  fi
  if [ -z "$chain" ]; then
    app=$(printf '%s' "${__CFBundleIdentifier:-}" | tr -cd 'A-Za-z0-9._-')
    p=$PPID; i=0
    while [ -n "$p" ] && [ "$p" -gt 1 ] 2>/dev/null && [ $i -lt 15 ]; do
      chain="$chain $p"
      p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
      i=$((i + 1))
    done
    chain=${chain# }
  fi
  printf '%s\n%s\n%s\n%s\n' "$transcript" "$cwd" "$app" "$chain" > "$meta/$sid"
fi

# What the current tool is working on (the command, file, search...), shown on the bar.
# Line 1: tool name, line 2: one-line detail.
base="$HOME/.claude/claudebar"
act="$base/activity"
fieldc() { v=$(field "$1"); case "$v" in *"Could not extract"*) v="" ;; esac; printf '%s' "$v"; }
tool_detail() {
  d=""
  case "$tool" in
    Bash) d=$(fieldc tool_input.command) ;;
    Edit|MultiEdit|Write|Read) fp=$(fieldc tool_input.file_path); [ -n "$fp" ] && d=$(basename "$fp") ;;
    NotebookEdit) fp=$(fieldc tool_input.notebook_path); [ -n "$fp" ] && d=$(basename "$fp") ;;
    Grep|Glob) d=$(fieldc tool_input.pattern) ;;
    WebFetch) d=$(fieldc tool_input.url | sed -E 's#^[A-Za-z]+://([^/]+).*#\1#') ;;
    WebSearch) d=$(fieldc tool_input.query) ;;
    Task|Agent) d=$(fieldc tool_input.description) ;;
  esac
  printf '%s' "$d" | tr '\n\t\r' '   ' | tr -d '\000-\037' | tr -s ' ' | cut -c1-200
}
event=$(fieldc hook_event_name)
approve=""
case "$event" in
  PreToolUse)
    mkdir -p "$act" 2>/dev/null
    printf '%s\n%s\n' "$tool" "$(tool_detail)" > "$act/$sid.tmp" && mv -f "$act/$sid.tmp" "$act/$sid"
    ;;
  PostToolUseFailure)
    # A failed tool call: the app shows a facepalm. First line of the error, e.g. "Exit code 1".
    if [ "$(fieldc is_interrupt)" != "true" ]; then
      mkdir -p "$base/errors" 2>/dev/null
      msg=$(fieldc error | head -n 1 | tr -d '\000-\037' | cut -c1-120)
      printf '%s\n%s\n' "$(date +%s)" "$msg" > "$base/errors/$sid.tmp" && mv -f "$base/errors/$sid.tmp" "$base/errors/$sid"
    fi
    ;;
  PermissionRequest)
    # Allow / deny from the Touch Bar: only when the app is running and the option is on.
    if [ -f "$base/approve-on" ] && { pgrep -x Claudinho >/dev/null 2>&1 || pgrep -x TouchbarClaude >/dev/null 2>&1; }; then
      approve=1
      mkdir -p "$base/requests" "$base/answers" 2>/dev/null
      rm -f "$base/answers/$sid"
      printf '%s\n%s\n%s\n' "$(date +%s)" "$tool" "$(tool_detail)" > "$base/requests/$sid.tmp" && mv -f "$base/requests/$sid.tmp" "$base/requests/$sid"
    fi
    ;;
  StopFailure)
    # Usage limit reached: remember when, and the error text (it may say when it resets).
    if [ "$(fieldc error)" = "rate_limit" ]; then
      msg=$(fieldc last_assistant_message | tr '\n\t\r' '   ' | tr -d '\000-\037' | cut -c1-300)
      det=$(fieldc error_details | tr '\n\t\r' '   ' | tr -d '\000-\037' | cut -c1-300)
      printf '%s\n%s\n%s\n' "$(date +%s)" "$msg" "$det" > "$base/limit.tmp" && mv -f "$base/limit.tmp" "$base/limit"
    fi
    rm -f "$act/$sid" "$base/requests/$sid"
    ;;
  UserPromptSubmit|Stop|SessionStart|SessionEnd) rm -f "$act/$sid" "$base/requests/$sid" ;;
esac
# Claude answered or ran a tool: the limit is over.
case "$event" in Stop|PostToolUse) rm -f "$base/limit" ;; esac

if [ "$state" = "end" ]; then
  rm -f "$f" "$HOME/.claude/claudebar/meta/$sid" "$act/$sid" "$base/errors/$sid" "$base/requests/$sid"
  exit 0
fi

now=$(date +%s)
pstate=""; psince=$now; pwork=$now
if [ -f "$f" ]; then
  read -r pstate psince pwork _rest < "$f"
fi

since=$now; work=$now
case "$state" in
  working)
    if [ "$pstate" = "working" ] || [ "$pstate" = "waiting" ]; then work=$pwork; fi
    [ "$pstate" = "working" ] && since=$psince
    ;;
  waiting|done)
    if [ "$pstate" = "working" ] || [ "$pstate" = "waiting" ]; then work=$pwork; fi
    [ "$pstate" = "$state" ] && since=$psince
    ;;
esac

printf '%s %s %s %s %s\n' "$state" "$since" "$work" "$now" "$tool" > "$f.tmp" && mv -f "$f.tmp" "$f"

# Permission request shown on the Touch Bar: wait up to 25 s for a tap there.
# "allow" / "deny" answer for you; "dialog" (or no answer) leaves it to the normal prompt.
if [ -n "$approve" ]; then
  i=0; answer=""
  while [ $i -lt 100 ]; do
    if [ -f "$base/answers/$sid" ]; then answer=$(cat "$base/answers/$sid"); break; fi
    sleep 0.25; i=$((i + 1))
  done
  rm -f "$base/requests/$sid" "$base/answers/$sid"
  case "$answer" in
    allow) printf '%s' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
    deny) printf '%s' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Negado pela Touch Bar"}}}' ;;
  esac
fi
exit 0
