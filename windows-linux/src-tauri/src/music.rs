//! Dançar no ritmo da música: o que está tocando agora, ou nada.
//! Windows: o controle de mídia do sistema (Spotify, navegador, Música…). Linux: `playerctl`.

use std::sync::Mutex;
use std::time::Duration;

static NOW: Mutex<Option<String>> = Mutex::new(None);

/// "Música — Artista" enquanto algo toca.
pub fn current() -> Option<String> {
    NOW.lock().unwrap().clone()
}

/// A cada 3 s, só com o ajuste ligado.
pub fn watch(enabled: impl Fn() -> bool) {
    loop {
        let v = if enabled() { now_playing() } else { None };
        *NOW.lock().unwrap() = v;
        std::thread::sleep(Duration::from_secs(3));
    }
}

#[cfg_attr(target_os = "macos", allow(dead_code))]
fn join(title: String, artist: String) -> Option<String> {
    let title = title.trim().to_string();
    if title.is_empty() { return None; }
    let artist = artist.trim();
    Some(if artist.is_empty() { title } else { format!("{title} — {artist}") })
}

#[cfg(windows)]
fn now_playing() -> Option<String> {
    use windows::Media::Control::{
        GlobalSystemMediaTransportControlsSessionManager as Manager,
        GlobalSystemMediaTransportControlsSessionPlaybackStatus as Playback,
    };
    let session = Manager::RequestAsync().ok()?.join().ok()?.GetCurrentSession().ok()?;
    if session.GetPlaybackInfo().ok()?.PlaybackStatus().ok()? != Playback::Playing { return None; }
    let p = session.TryGetMediaPropertiesAsync().ok()?.join().ok()?;
    join(p.Title().ok()?.to_string(), p.Artist().map(|a| a.to_string()).unwrap_or_default())
}

#[cfg(target_os = "linux")]
fn now_playing() -> Option<String> {
    use std::process::Command;
    let status = Command::new("playerctl").arg("status").output().ok()?;
    if String::from_utf8_lossy(&status.stdout).trim() != "Playing" { return None; }
    let out = Command::new("playerctl").args(["metadata", "--format", "{{title}}\t{{artist}}"]).output().ok()?;
    let s = String::from_utf8_lossy(&out.stdout).to_string();
    let (t, a) = s.split_once('\t').unwrap_or((s.as_str(), ""));
    join(t.to_string(), a.to_string())
}

#[cfg(target_os = "macos")]
fn now_playing() -> Option<String> { None }   // no Mac, a versão nativa cuida disso
