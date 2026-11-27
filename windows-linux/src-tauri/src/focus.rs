//! Duplo clique no Claudinho: traz para a frente a janela do app onde a sessão roda
//! (terminal, VS Code, app do Claude), mesmo minimizada.
//!
//! O hook guarda, uma vez por sessão, a cadeia de processos pais (linha 4 de `meta/<sessão>`).
//! Aqui, subimos por essa cadeia até achar um processo com janela.

use crate::paths;

/// Pais do processo atual, do mais próximo ao mais distante (até 15).
pub fn parent_chain() -> Vec<u32> {
    let mut out = vec![];
    let mut pid = std::process::id();
    for _ in 0..15 {
        match parent_of(pid) {
            Some(p) if p > 1 && !out.contains(&p) => { out.push(p); pid = p; }
            _ => break,
        }
    }
    out
}

/// Abre a sessão: a dada, ou a mais recente.
pub fn open_session(session: Option<&str>) -> bool {
    let sid = session.map(String::from).or_else(latest_session);
    let pids: Vec<u32> = sid
        .and_then(|s| std::fs::read_to_string(paths::dir("meta").join(s)).ok())
        .and_then(|m| m.lines().nth(3).map(String::from))
        .map(|l| l.split_whitespace().filter_map(|p| p.parse().ok()).collect())
        .unwrap_or_default();
    for pid in &pids {
        if focus_pid(*pid) { return true; }
    }
    // Sem pista da sessão: o app do Claude, se estiver aberto.
    focus_claude_app()
}

fn latest_session() -> Option<String> {
    let mut best: Option<(f64, String)> = None;
    for e in std::fs::read_dir(paths::dir("sessions")).into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        if name.ends_with(".tmp") { continue; }
        let up = std::fs::read_to_string(e.path()).ok()
            .and_then(|s| s.split_whitespace().nth(3).and_then(|x| x.parse::<f64>().ok())).unwrap_or(0.0);
        if best.as_ref().map_or(true, |b| up > b.0) { best = Some((up, name)); }
    }
    best.map(|b| b.1)
}

// ---------------------------------------------------------------- Windows
#[cfg(windows)]
mod imp {
    use windows::core::BOOL;
    use windows::Win32::Foundation::{CloseHandle, HWND, LPARAM};
    use windows::Win32::System::Diagnostics::ToolHelp::{
        CreateToolhelp32Snapshot, Process32FirstW, Process32NextW, PROCESSENTRY32W, TH32CS_SNAPPROCESS,
    };
    use windows::Win32::UI::WindowsAndMessaging::{
        EnumWindows, GetWindow, GetWindowTextLengthW, GetWindowThreadProcessId, IsIconic, IsWindowVisible,
        SetForegroundWindow, ShowWindow, GW_OWNER, SW_RESTORE,
    };

    /// (pid, pai, nome do executável) de todos os processos.
    fn processes() -> Vec<(u32, u32, String)> {
        let mut out = vec![];
        unsafe {
            let Ok(snap) = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0) else { return out };
            let mut e = PROCESSENTRY32W { dwSize: std::mem::size_of::<PROCESSENTRY32W>() as u32, ..Default::default() };
            if Process32FirstW(snap, &mut e).is_ok() {
                loop {
                    let n = e.szExeFile.iter().position(|&c| c == 0).unwrap_or(e.szExeFile.len());
                    out.push((e.th32ProcessID, e.th32ParentProcessID, String::from_utf16_lossy(&e.szExeFile[..n])));
                    if Process32NextW(snap, &mut e).is_err() { break; }
                }
            }
            let _ = CloseHandle(snap);
        }
        out
    }

    pub fn parent_of(pid: u32) -> Option<u32> {
        processes().into_iter().find(|p| p.0 == pid).map(|p| p.1)
    }

    struct Find { pid: u32, found: Option<HWND> }

    unsafe extern "system" fn each(h: HWND, l: LPARAM) -> BOOL {
        let f = &mut *(l.0 as *mut Find);
        let mut p = 0u32;
        GetWindowThreadProcessId(h, Some(&mut p));
        let top_level = GetWindow(h, GW_OWNER).map_or(true, |o| o.0.is_null());
        if p == f.pid && IsWindowVisible(h).as_bool() && top_level && GetWindowTextLengthW(h) > 0 {
            f.found = Some(h);
            return BOOL(0);
        }
        BOOL(1)
    }

    pub fn focus_pid(pid: u32) -> bool {
        let mut f = Find { pid, found: None };
        unsafe {
            let _ = EnumWindows(Some(each), LPARAM(&mut f as *mut Find as isize));
            if let Some(h) = f.found {
                if IsIconic(h).as_bool() { let _ = ShowWindow(h, SW_RESTORE); }
                let _ = SetForegroundWindow(h);
                return true;
            }
        }
        false
    }

    pub fn focus_claude_app() -> bool {
        processes().into_iter()
            .filter(|p| p.2.eq_ignore_ascii_case("claude.exe"))
            .any(|p| focus_pid(p.0))
    }
}

// ---------------------------------------------------------------- Linux (X11: wmctrl ou xdotool)
#[cfg(target_os = "linux")]
mod imp {
    use std::process::Command;

    pub fn parent_of(pid: u32) -> Option<u32> {
        let stat = std::fs::read_to_string(format!("/proc/{pid}/stat")).ok()?;
        // "pid (nome) estado ppid ...": o nome pode ter espaços, então parte do último ')'.
        stat.rsplit_once(')')?.1.split_whitespace().nth(1)?.parse().ok()
    }

    pub fn focus_pid(pid: u32) -> bool {
        // wmctrl -lp: "0x0400003  0 1234  host  Título"
        if let Ok(out) = Command::new("wmctrl").arg("-lp").output() {
            for line in String::from_utf8_lossy(&out.stdout).lines() {
                let cols: Vec<&str> = line.split_whitespace().collect();
                if cols.len() > 2 && cols[2] == pid.to_string() {
                    return Command::new("wmctrl").args(["-ia", cols[0]]).status().map_or(false, |s| s.success());
                }
            }
        }
        if let Ok(out) = Command::new("xdotool").args(["search", "--onlyvisible", "--pid", &pid.to_string()]).output() {
            if let Some(w) = String::from_utf8_lossy(&out.stdout).lines().next() {
                return Command::new("xdotool").args(["windowactivate", w]).status().map_or(false, |s| s.success());
            }
        }
        false
    }

    pub fn focus_claude_app() -> bool {
        Command::new("wmctrl").args(["-a", "Claude"]).status().map_or(false, |s| s.success())
    }
}

// ---------------------------------------------------------------- Mac (só para desenvolver; lá vale a versão nativa)
#[cfg(target_os = "macos")]
mod imp {
    pub fn parent_of(pid: u32) -> Option<u32> {
        let out = std::process::Command::new("ps").args(["-o", "ppid=", "-p", &pid.to_string()]).output().ok()?;
        String::from_utf8_lossy(&out.stdout).trim().parse().ok()
    }
    pub fn focus_pid(_pid: u32) -> bool { false }
    pub fn focus_claude_app() -> bool { false }
}

use imp::{focus_claude_app, focus_pid, parent_of};
