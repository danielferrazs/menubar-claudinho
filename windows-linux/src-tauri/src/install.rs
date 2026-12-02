//! `claudinho install` / `uninstall`: registra (ou remove) os hooks no `~/.claude/settings.json`.
//! Cada hook chama este mesmo executável: `"<caminho>" hook <estado>`.

use crate::lang::t;
use serde_json::{json, Value};

const EVENTS: [(&str, Option<&str>, &str); 10] = [
    ("SessionStart", None, "idle"),
    ("UserPromptSubmit", None, "working"),
    ("PreToolUse", Some("*"), "working"),
    ("PostToolUse", Some("*"), "working"),
    ("PostToolUseFailure", Some("*"), "working"),
    ("PermissionRequest", Some("*"), "waiting"),
    ("Notification", Some("permission_prompt"), "waiting"),
    ("Stop", None, "done"),
    ("StopFailure", None, "idle"),
    ("SessionEnd", None, "end"),
];
const MARK: &str = "claudinho";

fn settings_path() -> std::path::PathBuf {
    dirs::home_dir().unwrap_or_default().join(".claude").join("settings.json")
}

fn ours(group: &Value) -> bool {
    group["hooks"].as_array().map_or(false, |hs| hs.iter().any(|h| h["command"].as_str().map_or(false, |c| c.contains(MARK) && c.contains(" hook "))))
}

fn load() -> Value {
    std::fs::read_to_string(settings_path()).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_else(|| json!({}))
}

fn save(v: &Value) -> std::io::Result<()> {
    let p = settings_path();
    if p.exists() { std::fs::copy(&p, p.with_extension("json.claudinho-backup"))?; }
    if let Some(d) = p.parent() { std::fs::create_dir_all(d)?; }
    std::fs::write(&p, serde_json::to_string_pretty(v).unwrap())
}

fn remove_ours(s: &mut Value) {
    if let Some(hooks) = s["hooks"].as_object_mut() {
        for groups in hooks.values_mut() {
            if let Some(arr) = groups.as_array_mut() { arr.retain(|g| !ours(g)); }
        }
        hooks.retain(|_, g| g.as_array().map_or(true, |a| !a.is_empty()));
    }
    if s["hooks"].as_object().map_or(false, |h| h.is_empty()) { s.as_object_mut().unwrap().remove("hooks"); }
}

/// Os hooks deste executável já estão no settings.json?
pub fn is_installed() -> bool {
    load()["hooks"].as_object().map_or(false, |h| h.values().any(|g| g.as_array().map_or(false, |a| a.iter().any(ours))))
}

pub fn install(force: bool) -> i32 {
    if cfg!(target_os = "macos") && !force {
        eprintln!("{}", t("No Mac, use a versão nativa (macos/ no repositório), que também tem a Touch Bar. Use --force para instalar mesmo assim.",
                          "On a Mac, use the native version (macos/ in the repository), which also has the Touch Bar. Use --force to install anyway."));
        return 1;
    }
    let exe = match std::env::current_exe() { Ok(p) => p, Err(e) => { eprintln!("{}: {e}", t("Não achei o executável", "Couldn't find the executable")); return 1; } };
    let exe = exe.to_string_lossy().to_string();
    let mut s = load();
    remove_ours(&mut s);
    if !s["hooks"].is_object() { s["hooks"] = json!({}); }
    for (ev, matcher, state) in EVENTS {
        // PermissionRequest espera até 25 s por um toque em Permitir / Negar.
        let timeout = if ev == "PermissionRequest" { 30 } else { 5 };
        let mut g = json!({ "hooks": [{ "type": "command", "command": format!("\"{exe}\" hook {state}"), "timeout": timeout }] });
        if let Some(m) = matcher { g["matcher"] = json!(m); }
        let list = s["hooks"].as_object_mut().unwrap().entry(ev).or_insert_with(|| json!([]));
        list.as_array_mut().unwrap().push(g);
    }
    match save(&s) {
        Ok(_) => { println!("{} {}", t("Hooks instalados em", "Hooks installed in"), settings_path().display()); 0 }
        Err(e) => { eprintln!("{}: {e}", t("Não consegui salvar o settings.json", "Couldn't save settings.json")); 1 }
    }
}

pub fn uninstall() -> i32 {
    let mut s = load();
    remove_ours(&mut s);
    match save(&s) {
        Ok(_) => { println!("{}", t("Hooks do Claudinho removidos.", "Claudinho's hooks removed.")); 0 }
        Err(e) => { eprintln!("{}: {e}", t("Não consegui salvar o settings.json", "Couldn't save settings.json")); 1 }
    }
}
