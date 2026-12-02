//! `claudinho hook <estado>`: o hook do Claude Code, dentro do próprio executável.
//! Faz o mesmo que `hooks/claudebar-hook.sh` da versão Mac, sem depender de shell nem `plutil`:
//! grava em `~/.claude/claudebar/` o que cada sessão está fazendo.
//! Fica em silêncio no stdout, exceto a resposta do PermissionRequest (Permitir / Negar).

use crate::paths::{self, now, write_atomic};
use serde_json::Value;
use std::io::{Read, Write};
use std::time::Duration;

fn field<'a>(v: &'a Value, path: &str) -> &'a Value {
    path.split('.').fold(v, |acc, k| &acc[k])
}
fn text(v: &Value, path: &str) -> String {
    match field(v, path) {
        Value::String(s) => s.clone(),
        Value::Bool(b) => b.to_string(),
        Value::Number(n) => n.to_string(),
        _ => String::new(),
    }
}
fn only(s: &str, ok: fn(char) -> bool) -> String {
    s.chars().filter(|c| ok(*c)).collect()
}
/// Uma linha só, sem caracteres de controle, até 200 caracteres.
fn one_line(s: &str, max: usize) -> String {
    let s: String = s.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
    let s = s.split_whitespace().collect::<Vec<_>>().join(" ");
    s.chars().take(max).collect()
}
fn file_name(p: &str) -> String {
    p.rsplit(['/', '\\']).next().unwrap_or("").to_string()
}

/// O que a ferramenta está fazendo: o comando, o arquivo, a busca, o site...
fn tool_detail(input: &Value, tool: &str) -> String {
    let d = match tool {
        "Bash" | "PowerShell" => text(input, "tool_input.command"),
        "Edit" | "MultiEdit" | "Write" | "Read" => file_name(&text(input, "tool_input.file_path")),
        "NotebookEdit" => file_name(&text(input, "tool_input.notebook_path")),
        "Grep" | "Glob" => text(input, "tool_input.pattern"),
        "WebFetch" => {
            let u = text(input, "tool_input.url");
            u.split("://").nth(1).unwrap_or(&u).split('/').next().unwrap_or("").to_string()
        }
        "WebSearch" => text(input, "tool_input.query"),
        "Task" | "Agent" => text(input, "tool_input.description"),
        _ => String::new(),
    };
    one_line(&d, 200)
}

pub fn run(state: &str) -> i32 {
    let mut raw = String::new();
    let _ = std::io::stdin().read_to_string(&mut raw);
    let input: Value = serde_json::from_str(&raw).unwrap_or(Value::Null);

    let base = paths::base();
    let mut sid = only(&text(&input, "session_id"), |c| c.is_ascii_alphanumeric() || c == '_' || c == '-');
    if sid.is_empty() {
        sid = "default".into();
    }
    let tool = only(&text(&input, "tool_name"), |c| c.is_ascii_alphanumeric() || "_.-".contains(c));
    let event = text(&input, "hook_event_name");
    let session_file = base.join("sessions").join(&sid);
    let act = base.join("activity").join(&sid);
    let req = base.join("requests").join(&sid);
    let ans = base.join("answers").join(&sid);

    // Onde está o transcript e a pasta da sessão (o app lê modelo, uso e projeto daí).
    let transcript = text(&input, "transcript_path");
    // Linha 4: a cadeia de processos pais, para o duplo clique achar a janela da sessão
    // (calculada uma vez por sessão).
    if !transcript.is_empty() && state != "end" {
        let meta = base.join("meta").join(&sid);
        let chain = std::fs::read_to_string(&meta).ok()
            .and_then(|m| m.lines().nth(3).map(String::from)).filter(|c| !c.trim().is_empty())
            .unwrap_or_else(|| crate::focus::parent_chain().iter().map(|p| p.to_string()).collect::<Vec<_>>().join(" "));
        write_atomic(&meta, &format!("{}\n{}\n\n{}\n", transcript, text(&input, "cwd"), chain));
    }

    let mut approve = false;
    match event.as_str() {
        "PreToolUse" => write_atomic(&act, &format!("{}\n{}\n", tool, tool_detail(&input, &tool))),
        "PostToolUseFailure" => {
            if text(&input, "is_interrupt") != "true" {
                let first = text(&input, "error").lines().next().unwrap_or("").to_string();
                write_atomic(&base.join("errors").join(&sid), &format!("{}\n{}\n", now() as i64, one_line(&first, 120)));
            }
        }
        "PermissionRequest" => {
            // Permitir / Negar pelo app: só com o app aberto e a opção ligada.
            if base.join("approve-on").exists() && paths::app_alive() {
                approve = true;
                let _ = std::fs::remove_file(&ans);
                write_atomic(&req, &format!("{}\n{}\n{}\n", now() as i64, tool, tool_detail(&input, &tool)));
            }
        }
        "StopFailure" => {
            if text(&input, "error") == "rate_limit" {
                write_atomic(&base.join("limit"), &format!(
                    "{}\n{}\n{}\n", now() as i64,
                    one_line(&text(&input, "last_assistant_message"), 300),
                    one_line(&text(&input, "error_details"), 300)));
            }
            let _ = std::fs::remove_file(&act);
            let _ = std::fs::remove_file(&req);
        }
        "UserPromptSubmit" | "Stop" | "SessionStart" | "SessionEnd" => {
            let _ = std::fs::remove_file(&act);
            let _ = std::fs::remove_file(&req);
        }
        _ => {}
    }
    if event == "Stop" || event == "PostToolUse" {
        let _ = std::fs::remove_file(base.join("limit"));   // o Claude respondeu: acabou o limite
    }

    if state == "end" {
        for p in [session_file.clone(), base.join("meta").join(&sid), act, base.join("errors").join(&sid), req] {
            let _ = std::fs::remove_file(p);
        }
        return 0;
    }

    // estado  desde  inícioDoTrabalho  atualizado  ferramenta   (igual à versão Mac)
    let t = now() as i64;
    let (mut pstate, mut psince, mut pwork) = (String::new(), t, t);
    if let Ok(s) = std::fs::read_to_string(&session_file) {
        let parts: Vec<&str> = s.split_whitespace().collect();
        if parts.len() >= 3 {
            pstate = parts[0].to_string();
            psince = parts[1].parse().unwrap_or(t);
            pwork = parts[2].parse().unwrap_or(t);
        }
    }
    let (mut since, mut work) = (t, t);
    let busy = pstate == "working" || pstate == "waiting";
    match state {
        "working" => {
            if busy { work = pwork; }
            if pstate == "working" { since = psince; }
        }
        "waiting" | "done" => {
            if busy { work = pwork; }
            if pstate == state { since = psince; }
        }
        _ => {}
    }
    write_atomic(&session_file, &format!("{} {} {} {} {}\n", state, since, work, t, tool));

    // Pedido de permissão: espera até 25 s por um toque em Permitir / Negar.
    if approve {
        let mut answer = String::new();
        for _ in 0..100 {
            if let Ok(a) = std::fs::read_to_string(&ans) {
                answer = a.trim().to_string();
                break;
            }
            std::thread::sleep(Duration::from_millis(250));
        }
        let _ = std::fs::remove_file(&req);
        let _ = std::fs::remove_file(&ans);
        let out = match answer.as_str() {
            "allow" => r#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#,
            "deny" => if crate::lang::is_pt() {
                r#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Negado pelo Claudinho"}}}"#
            } else {
                r#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Denied by Claudinho"}}}"#
            },
            _ => "",
        };
        if !out.is_empty() {
            let _ = std::io::stdout().write_all(out.as_bytes());
        }
    }
    0
}
