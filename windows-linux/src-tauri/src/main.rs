// Claudinho — versão Windows e Linux (Tauri).
//   claudinho                 abre o app (bandeja, painel, tirinha)
//   claudinho hook <estado>   hook do Claude Code (chamado pelo settings.json)
//   claudinho install         registra os hooks no ~/.claude/settings.json
//   claudinho uninstall       remove os hooks
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod hook;
mod install;
mod paths;
mod status;
mod tray;

use status::Status;
use std::sync::Mutex;
use std::time::Duration;
use tauri_plugin_autostart::{MacosLauncher, ManagerExt};
use tauri::{
    menu::{CheckMenuItem, Menu, MenuItem, PredefinedMenuItem},
    tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent},
    AppHandle, Emitter, Manager, PhysicalPosition, Rect, WindowEvent,
};

pub struct AppState {
    pub status: Mutex<Status>,
    mood_since: Mutex<f64>,
    pinned: Mutex<bool>,
}

#[derive(serde::Serialize, Clone)]
struct Payload {
    status: Status,
    mood_since: f64,
    pinned: bool,
}

fn payload(app: &AppHandle) -> Payload {
    let st = app.state::<AppState>();
    let status = st.status.lock().unwrap().clone();
    let mood_since = *st.mood_since.lock().unwrap();
    let pinned = *st.pinned.lock().unwrap();
    Payload { status, mood_since, pinned }
}

#[tauri::command]
fn get_status(app: AppHandle) -> Payload {
    payload(&app)
}

/// Permitir / Negar / Ver, vindo do painel ou da tirinha.
#[tauri::command]
fn answer(app: AppHandle, value: String) {
    let sid = app.state::<AppState>().status.lock().unwrap().request_session.clone();
    if let Some(sid) = sid {
        status::answer(&sid, &value);
    }
}

#[tauri::command]
fn set_pinned(app: AppHandle, pinned: bool) {
    *app.state::<AppState>().pinned.lock().unwrap() = pinned;
    let _ = app.emit("status", payload(&app));
}

#[tauri::command]
fn hide_panel(app: AppHandle) {
    if let Some(w) = app.get_webview_window("panel") {
        let _ = w.hide();
    }
}

/// Abre o painel colado no ícone da bandeja (embaixo dele no Linux/Mac, em cima dele no Windows).
fn toggle_panel(app: &AppHandle, tray: Rect) {
    let Some(w) = app.get_webview_window("panel") else { return };
    if w.is_visible().unwrap_or(false) {
        let _ = w.hide();
        return;
    }
    let scale = w.scale_factor().unwrap_or(1.0);
    let pos: PhysicalPosition<f64> = tray.position.to_physical(scale);
    let size = tray.size.to_physical::<f64>(scale);
    let panel = w.outer_size().unwrap_or_default();
    let (pw, ph) = (panel.width as f64, panel.height as f64);
    let monitor = w.monitor_from_point(pos.x, pos.y).ok().flatten().or_else(|| w.primary_monitor().ok().flatten());
    let (mx, my, mw, mh) = monitor
        .map(|m| (m.position().x as f64, m.position().y as f64, m.size().width as f64, m.size().height as f64))
        .unwrap_or((0.0, 0.0, 1920.0, 1080.0));
    let mut x = pos.x + size.width / 2.0 - pw / 2.0;
    x = x.clamp(mx + 8.0, mx + mw - pw - 8.0);
    let gap = 6.0 * scale;
    let y = if pos.y < my + mh / 2.0 { pos.y + size.height + gap } else { pos.y - ph - gap };
    let _ = w.set_position(PhysicalPosition::new(x, y));
    let _ = w.show();
    let _ = w.set_focus();
}

fn toggle_strip(app: &AppHandle, show: bool) {
    let Some(w) = app.get_webview_window("strip") else { return };
    if show {
        // Primeira vez: canto superior direito da tela principal.
        if let Ok(Some(m)) = w.primary_monitor() {
            let scale = m.scale_factor();
            let size = w.outer_size().unwrap_or_default();
            let x = m.position().x as f64 + m.size().width as f64 - size.width as f64 - 16.0 * scale;
            let y = m.position().y as f64 + 48.0 * scale;
            if w.outer_position().map(|p| p.x == 0 && p.y == 0).unwrap_or(true) {
                let _ = w.set_position(PhysicalPosition::new(x, y));
            }
        }
        let _ = w.show();
    } else {
        let _ = w.hide();
    }
}

/// A cada 0,4 s: lê o status, avisa as janelas quando muda, e dá o "sinal de vida" para o hook.
fn pulse(app: AppHandle) {
    let mut last_alive = 0.0;
    loop {
        let st = app.state::<AppState>();
        let prev = st.status.lock().unwrap().clone();
        let since = *st.mood_since.lock().unwrap();
        let idle_for = if prev.mood == "idle" { paths::now() - since } else { 0.0 };
        let next = status::compute(idle_for);
        if next != prev {
            if next.mood != prev.mood {
                *st.mood_since.lock().unwrap() = paths::now();
            }
            *st.status.lock().unwrap() = next.clone();
            if let Some(tray) = app.tray_by_id("main") {
                let _ = tray.set_tooltip(Some(format!("{} — {}", next.title.trim_end_matches('.'), next.subtitle)));
            }
            let _ = app.emit("status", payload(&app));
        }
        let t = paths::now();
        if t - last_alive > 2.0 {
            last_alive = t;
            paths::write_atomic(&paths::heartbeat_file(), &format!("{}", t));
            let flag = paths::base().join("approve-on");
            if !flag.exists() {
                paths::write_atomic(&flag, "");
            }
        }
        std::thread::sleep(Duration::from_millis(400));
    }
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    match args.get(1).map(String::as_str) {
        Some("hook") => std::process::exit(hook::run(args.get(2).map(String::as_str).unwrap_or("idle"))),
        Some("install") => std::process::exit(install::install(args.iter().any(|a| a == "--force"))),
        Some("uninstall") => std::process::exit(install::uninstall()),
        _ => {}
    }

    tauri::Builder::default()
        .plugin(tauri_plugin_autostart::init(MacosLauncher::LaunchAgent, None))
        .manage(AppState {
            status: Mutex::new(status::compute(0.0)),
            mood_since: Mutex::new(paths::now()),
            pinned: Mutex::new(false),
        })
        .invoke_handler(tauri::generate_handler![get_status, answer, set_pinned, hide_panel])
        .setup(|app| {
            let strip_item = CheckMenuItem::with_id(app, "strip", "Tirinha flutuante", true, false, None::<&str>)?;
            let autostart_on = app.autolaunch().is_enabled().unwrap_or(false);
            let login_item = CheckMenuItem::with_id(app, "autostart", "Iniciar com o sistema", true, autostart_on, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", "Sair do Claudinho", true, None::<&str>)?;
            // Liga o Claudinho ao Claude Code (registra os hooks), sem precisar do terminal.
            let connected = install::is_installed();
            let connect = MenuItem::with_id(app, "connect",
                if connected { "Conectado ao Claude Code ✓" } else { "Conectar ao Claude Code" }, !connected, None::<&str>)?;
            // No Mac, quem conversa com o Claude Code é a versão nativa: lá esse item não aparece.
            let menu = if cfg!(target_os = "macos") {
                Menu::with_items(app, &[&strip_item, &login_item, &PredefinedMenuItem::separator(app)?, &quit])?
            } else {
                Menu::with_items(app, &[&connect, &PredefinedMenuItem::separator(app)?, &strip_item, &login_item,
                                        &PredefinedMenuItem::separator(app)?, &quit])?
            };
            let connect_item = connect.clone();
            let strip_check = strip_item.clone();
            let login_check = login_item.clone();
            TrayIconBuilder::with_id("main")
                .icon(app.default_window_icon().cloned().expect("ícone"))
                .tooltip("Claudinho")
                .menu(&menu)
                .show_menu_on_left_click(false)
                .on_menu_event(move |app, e| match e.id().as_ref() {
                    "strip" => toggle_strip(app, strip_check.is_checked().unwrap_or(false)),
                    "connect" => {
                        if install::install(true) == 0 {
                            let _ = connect_item.set_text("Conectado ao Claude Code ✓");
                            let _ = connect_item.set_enabled(false);
                        } else {
                            let _ = connect_item.set_text("Não deu para conectar (veja o README)");
                        }
                    }
                    "autostart" => {
                        let al = app.autolaunch();
                        let _ = if login_check.is_checked().unwrap_or(false) { al.enable() } else { al.disable() };
                    }
                    "quit" => {
                        let _ = std::fs::remove_file(paths::base().join("approve-on"));
                        app.exit(0);
                    }
                    _ => {}
                })
                .on_tray_icon_event(|tray, e| {
                    if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, rect, .. } = e {
                        toggle_panel(tray.app_handle(), rect);
                    }
                })
                .build(app)?;

            let handle = app.handle().clone();
            std::thread::spawn(move || pulse(handle));
            let handle = app.handle().clone();
            std::thread::spawn(move || tray::animate(handle));
            Ok(())
        })
        .on_window_event(|w, e| {
            // Painel desafixado: fecha ao clicar fora.
            if w.label() == "panel" {
                if let WindowEvent::Focused(false) = e {
                    if !*w.app_handle().state::<AppState>().pinned.lock().unwrap() {
                        let _ = w.hide();
                    }
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("erro ao abrir o Claudinho");
}
