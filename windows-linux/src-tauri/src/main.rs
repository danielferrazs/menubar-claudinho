// Claudinho — versão Windows e Linux (Tauri).
//   claudinho                 abre o app (bandeja, painel, tirinha)
//   claudinho hook <estado>   hook do Claude Code (chamado pelo settings.json)
//   claudinho install         registra os hooks no ~/.claude/settings.json
//   claudinho uninstall       remove os hooks
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod achievements;
mod holidays;
mod hook;
mod install;
mod lang;
mod limit;
mod focus;
mod music;
mod paths;
mod reply;
mod personality;
mod pet;
mod settings;
mod stats;
mod status;
mod tray;
mod weather;

use personality::Engine;
use serde_json::{json, Value};
use status::Status;
use std::sync::Mutex;
use std::time::Duration;
use tauri_plugin_autostart::{MacosLauncher, ManagerExt};
use tauri::{
    menu::{CheckMenuItem, Menu, MenuItem, PredefinedMenuItem},
    tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent},
    AppHandle, Emitter, Manager, PhysicalPosition, Rect, WindowEvent, Wry,
};

pub struct AppState {
    pub status: Mutex<Status>,
    mood_since: Mutex<f64>,
    pinned: Mutex<bool>,
    engine: Mutex<Engine>,
}

/// O item "Tirinha flutuante" da bandeja (fica em dia com o ajuste `floating`).
struct StripCheck(CheckMenuItem<Wry>);

/// Os itens do menu da bandeja, para trocar os textos quando o idioma muda.
struct TrayTexts {
    open: MenuItem<Wry>,
    connect: MenuItem<Wry>,
    strip: CheckMenuItem<Wry>,
    login: CheckMenuItem<Wry>,
    quit: MenuItem<Wry>,
}

fn connect_text(connected: bool) -> &'static str {
    if connected {
        lang::t("Conectado ao Claude Code ✓", "Connected to Claude Code ✓")
    } else {
        lang::t("Conectar ao Claude Code", "Connect to Claude Code")
    }
}

/// O idioma mudou: textos do menu da bandeja e o status de agora, já no idioma novo.
fn apply_language(app: &AppHandle) {
    if let Some(m) = app.try_state::<TrayTexts>() {
        let _ = m.open.set_text(lang::t("Abrir Claudinho…", "Open Claudinho…"));
        let _ = m.strip.set_text(lang::t("Tirinha flutuante", "Floating strip"));
        let _ = m.login.set_text(lang::t("Iniciar com o sistema", "Start with the system"));
        let _ = m.quit.set_text(lang::t("Sair do Claudinho", "Quit Claudinho"));
        let connected = install::is_installed();
        let _ = m.connect.set_text(connect_text(connected));
        let _ = m.connect.set_enabled(!connected);
    }
    let st = app.state::<AppState>();
    let next = {
        let mut eng = st.engine.lock().unwrap();
        let now = paths::now();
        let ctx = eng.ctx(now);
        let (base, working) = status::compute(&ctx);
        eng.tick(base, working, now)
    };
    *st.status.lock().unwrap() = next.clone();
    if let Some(tray) = app.tray_by_id("main") {
        let _ = tray.set_tooltip(Some(format!("{} — {}", next.title.trim_end_matches('.'), next.subtitle)));
    }
    let _ = app.emit("status", payload(app));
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
fn get_stats() -> Value {
    stats::current().unwrap_or_default().to_json(holidays::today_date())
}

#[tauri::command]
fn get_progress() -> Value {
    let s = stats::current().unwrap_or_default();
    let xp = pet::xp(&s, settings::read(|d| d.unlocked.len()));
    let level = pet::level(xp);
    let p = pet::PetState::from(&s, paths::now(), holidays::today_date());
    json!({
        "xp": xp, "level": level, "title": pet::title(level), "progress": pet::progress(xp), "nextLevelAt": pet::start_of(level + 1),
        "pet": { "energy": p.energy, "happiness": p.happiness, "label": p.label(), "sad": p.sad() },
    })
}

#[tauri::command]
fn get_achievements() -> Value {
    settings::read(achievements::list_json)
}

#[tauri::command]
fn get_birthdays() -> Vec<holidays::Birthday> {
    holidays::sorted(holidays::read_birthdays())
}

#[tauri::command]
fn save_birthdays(app: AppHandle, list: Vec<holidays::Birthday>) {
    holidays::save_birthdays(&list);
    app.state::<AppState>().engine.lock().unwrap().achievements_dirty = true;
    let _ = app.emit("stats", ());
}

#[tauri::command]
fn get_holidays() -> Value {
    let today = holidays::today().map(|h| json!({ "title": h.title, "subtitle": h.subtitle, "costume": h.costume }));
    let next = holidays::next(holidays::today_date(), &holidays::birthdays_cached())
        .map(|(d, h)| json!({ "date": stats::day_key(d), "title": h.title, "subtitle": h.subtitle }));
    json!({ "today": today, "next": next })
}

#[tauri::command]
fn get_settings() -> Value {
    settings::read(settings::Data::to_settings_json)
}

#[tauri::command]
fn set_setting(app: AppHandle, key: String, value: Value) -> Result<(), String> {
    if !settings::update(|d| settings::set(d, &key, &value)) {
        return Err(format!("{}: {key}", lang::t("ajuste desconhecido ou valor inválido", "unknown setting or invalid value")));
    }
    match key.as_str() {
        "language" => {
            apply_language(&app);
            // As conquistas comemoradas daqui pra frente saem no idioma novo.
            app.state::<AppState>().engine.lock().unwrap().achievements_dirty = true;
        }
        "city" | "weather" => {
            weather::refresh_soon();
            app.state::<AppState>().engine.lock().unwrap().achievements_dirty = true;
        }
        "floating" => apply_floating(&app),
        "approve" => sync_approve_flag(),
        _ => {}
    }
    let _ = app.emit("stats", ());
    Ok(())
}

#[tauri::command]
fn get_weather() -> Value {
    weather::current().to_json()
}

#[tauri::command]
fn get_wardrobe() -> Value {
    let s = stats::current().unwrap_or_default();
    settings::read(|d| {
        let level = pet::level(pet::xp(&s, d.unlocked.len()));
        Value::Array(
            pet::ACCESSORIES
                .iter()
                .map(|a| json!({
                    "id": a.id, "name": a.name(), "slot": a.slot, "unlockHint": a.hint(),
                    "unlocked": a.unlocked(level, &d.unlocked), "worn": d.outfit.get(a.slot).map(String::as_str) == Some(a.id),
                }))
                .collect(),
        )
    })
}

#[tauri::command]
fn set_outfit(app: AppHandle, slot: String, id: Option<String>) -> Result<(), String> {
    if !pet::SLOTS.contains(&slot.as_str()) {
        return Err(format!("{}: {slot}", lang::t("lugar desconhecido", "unknown slot")));
    }
    match id.filter(|i| !i.is_empty()) {
        Some(id) => {
            if pet::accessory(&id).map(|a| a.slot) != Some(slot.as_str()) {
                return Err(if lang::is_pt() { format!("{id} não vai em {slot}") } else { format!("{id} doesn't go on {slot}") });
            }
            settings::update(|d| d.outfit.insert(slot, id));
        }
        None => {
            settings::update(|d| d.outfit.remove(&slot));
        }
    }
    app.state::<AppState>().engine.lock().unwrap().achievements_dirty = true;
    Ok(())
}

/// A próxima dança (como os 5 toques no Claudinho).
#[tauri::command]
fn dance(app: AppHandle) {
    app.state::<AppState>().engine.lock().unwrap().dance(None, paths::now());
}

#[tauri::command]
fn preview_scene(app: AppHandle, scene: Value, title: Option<String>, subtitle: Option<String>, seconds: Option<f64>) {
    app.state::<AppState>().engine.lock().unwrap().preview(
        &scene, title.unwrap_or_default(), subtitle.unwrap_or_default(), seconds.unwrap_or(8.0), paths::now());
}

/// Duplo clique no Claudinho: traz para a frente a janela da sessão (mesmo minimizada).
#[tauri::command]
fn open_session() -> bool {
    focus::open_session(None)
}

#[tauri::command]
fn open_app_window(app: AppHandle) {
    show_app_window(&app);
}

fn show_app_window(app: &AppHandle) {
    if let Some(w) = app.get_webview_window("app") {
        let _ = w.unminimize();
        let _ = w.show();
        let _ = w.set_focus();
    }
}

/// A tirinha segue o ajuste `floating` ("auto" aqui é como "always": não há Touch Bar).
fn apply_floating(app: &AppHandle) {
    let show = settings::read(|d| d.floating()) != "never";
    if let Some(c) = app.try_state::<StripCheck>() {
        let _ = c.0.set_checked(show);
    }
    toggle_strip(app, show);
}

/// O hook só espera Permitir / Negar quando este arquivo existe (ajuste ligado e app aberto).
fn sync_approve_flag() {
    let flag = paths::base().join("approve-on");
    if settings::on("approve") {
        if !flag.exists() {
            paths::write_atomic(&flag, "");
        }
    } else {
        let _ = std::fs::remove_file(flag);
    }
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

/// A cada 0,4 s: lê o status, passa pela personalidade, avisa as janelas quando muda,
/// e dá o "sinal de vida" para o hook.
fn pulse(app: AppHandle) {
    let mut last_alive = 0.0;
    loop {
        let st = app.state::<AppState>();
        let prev = st.status.lock().unwrap().clone();
        let now = paths::now();
        let (next, celebrated) = {
            let mut eng = st.engine.lock().unwrap();
            let ctx = eng.ctx(now);
            let (base, working) = status::compute(&ctx);
            let next = eng.tick(base, working, now);
            let mut celebrated = false;
            if eng.achievements_dirty {
                match stats::current() {
                    Some(s) => celebrated = eng.check_achievements(&s, now),
                    None => eng.achievements_dirty = false, // a primeira leitura das estatísticas confere
                }
            }
            (next, celebrated)
        };
        if celebrated {
            let _ = app.emit("stats", ());
        }
        if next != prev {
            if next.mood != prev.mood {
                *st.mood_since.lock().unwrap() = now;
            }
            *st.status.lock().unwrap() = next.clone();
            if next.title != prev.title || next.subtitle != prev.subtitle {
                if let Some(tray) = app.tray_by_id("main") {
                    let _ = tray.set_tooltip(Some(format!("{} — {}", next.title.trim_end_matches('.'), next.subtitle)));
                }
            }
            let _ = app.emit("status", payload(&app));
        }
        if now - last_alive > 2.0 {
            last_alive = now;
            paths::write_atomic(&paths::heartbeat_file(), &format!("{}", now));
            sync_approve_flag();
        }
        std::thread::sleep(Duration::from_millis(400));
    }
}

/// A cada minuto: os transcripts novos viram estatísticas (e talvez conquistas).
fn watch_stats(app: AppHandle) {
    let mut store = stats::StatsStore::default();
    loop {
        store.scan(&paths::projects_dir());
        let snap = store.snapshot();
        if stats::publish(snap.clone()) {
            app.state::<AppState>().engine.lock().unwrap().check_achievements(&snap, paths::now());
            let _ = app.emit("stats", ());
        }
        std::thread::sleep(Duration::from_secs(60));
    }
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    match args.get(1).map(String::as_str) {
        Some("hook") => std::process::exit(hook::run(args.get(2).map(String::as_str).unwrap_or("idle"))),
        Some("install") => std::process::exit(install::install(args.iter().any(|a| a == "--force"))),
        Some("uninstall") => std::process::exit(install::uninstall()),
        // Diagnóstico: imprime, em JSON, o que a janela do app recebe (sem abrir nada).
        Some("dump") => {
            let mut store = stats::StatsStore::default();
            store.scan(&paths::projects_dir());
            stats::publish(store.snapshot());
            let out = json!({
                "get_stats": get_stats(), "get_progress": get_progress(), "get_achievements": get_achievements(),
                "get_birthdays": get_birthdays(), "get_holidays": get_holidays(), "get_settings": get_settings(),
                "get_weather": get_weather(), "get_wardrobe": get_wardrobe(),
            });
            println!("{}", serde_json::to_string_pretty(&out).unwrap());
            std::process::exit(0);
        }
        _ => {}
    }

    tauri::Builder::default()
        .plugin(tauri_plugin_autostart::init(MacosLauncher::LaunchAgent, None))
        .manage(AppState {
            status: Mutex::new(status::compute(&status::Ctx { idle_for: 0.0, hour: 12, sleep: false, approve: false, pet_sad: false, now_playing: None }).0),
            mood_since: Mutex::new(paths::now()),
            pinned: Mutex::new(false),
            engine: Mutex::new(Engine::new()),
        })
        .invoke_handler(tauri::generate_handler![
            get_status, answer, set_pinned, hide_panel, get_stats, get_progress, get_achievements, get_birthdays,
            save_birthdays, get_holidays, get_settings, set_setting, get_weather, get_wardrobe, set_outfit, dance,
            preview_scene, open_app_window, open_session])
        .setup(|app| {
            let open = MenuItem::with_id(app, "open", lang::t("Abrir Claudinho…", "Open Claudinho…"), true, None::<&str>)?;
            let floating_on = settings::read(|d| d.floating()) != "never";
            let strip_item = CheckMenuItem::with_id(app, "strip", lang::t("Tirinha flutuante", "Floating strip"), true, floating_on, None::<&str>)?;
            app.manage(StripCheck(strip_item.clone()));
            let autostart_on = app.autolaunch().is_enabled().unwrap_or(false);
            let login_item = CheckMenuItem::with_id(app, "autostart", lang::t("Iniciar com o sistema", "Start with the system"), true, autostart_on, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", lang::t("Sair do Claudinho", "Quit Claudinho"), true, None::<&str>)?;
            // Liga o Claudinho ao Claude Code (registra os hooks), sem precisar do terminal.
            let connected = install::is_installed();
            let connect = MenuItem::with_id(app, "connect", connect_text(connected), !connected, None::<&str>)?;
            app.manage(TrayTexts { open: open.clone(), connect: connect.clone(), strip: strip_item.clone(), login: login_item.clone(), quit: quit.clone() });
            // No Mac, quem conversa com o Claude Code é a versão nativa: lá esse item não aparece.
            let menu = if cfg!(target_os = "macos") {
                Menu::with_items(app, &[&open, &PredefinedMenuItem::separator(app)?, &strip_item, &login_item,
                                        &PredefinedMenuItem::separator(app)?, &quit])?
            } else {
                Menu::with_items(app, &[&open, &PredefinedMenuItem::separator(app)?, &connect, &PredefinedMenuItem::separator(app)?,
                                        &strip_item, &login_item, &PredefinedMenuItem::separator(app)?, &quit])?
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
                    "open" => show_app_window(app),
                    "strip" => {
                        let on = strip_check.is_checked().unwrap_or(false);
                        settings::update(|d| d.floating = Some(if on { "always" } else { "never" }.into()));
                        toggle_strip(app, on);
                    }
                    "connect" => {
                        if install::install(true) == 0 {
                            let _ = connect_item.set_text(connect_text(true));
                            let _ = connect_item.set_enabled(false);
                        } else {
                            let _ = connect_item.set_text(lang::t("Não deu para conectar (veja o README)", "Couldn't connect (see the README)"));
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

            if floating_on {
                toggle_strip(app.handle(), true);
            }
            let handle = app.handle().clone();
            std::thread::spawn(move || pulse(handle));
            let handle = app.handle().clone();
            std::thread::spawn(move || watch_stats(handle));
            let handle = app.handle().clone();
            std::thread::spawn(move || weather::run(move || { let _ = handle.emit("stats", ()); }));
            let handle = app.handle().clone();
            std::thread::spawn(move || tray::animate(handle));
            std::thread::spawn(|| music::watch(|| settings::read(|d| d.on("music"))));
            Ok(())
        })
        .on_window_event(|w, e| {
            // A janela do app só se esconde ao fechar (abre de novo pela bandeja).
            if w.label() == "app" {
                if let WindowEvent::CloseRequested { api, .. } = e {
                    api.prevent_close();
                    let _ = w.hide();
                }
            }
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
