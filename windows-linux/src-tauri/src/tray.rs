//! O Claudinho animado no ícone da bandeja: troca os quadros de acordo com o estado.

use crate::AppState;
use std::time::Duration;
use tauri::{image::Image, AppHandle, Manager};

include!(concat!(env!("OUT_DIR"), "/tray_frames.rs"));

const MIN_MS: u64 = 250;

pub fn animate(app: AppHandle) {
    // Decodifica todos os quadros uma vez só.
    let sets: Vec<(&str, u64, Vec<Image<'static>>)> = TRAY_FRAMES
        .iter()
        .map(|(mood, ms, frames)| (*mood, *ms, frames.iter().filter_map(|b| Image::from_bytes(b).ok()).collect()))
        .collect();
    let mut current = "";
    let mut i = 0usize;
    loop {
        let (mood, sleeping) = {
            let st = app.state::<AppState>();
            let s = st.status.lock().unwrap();
            (s.mood.clone(), s.sleeping)
        };
        let want = if sleeping { "sleep" } else { mood.as_str() };
        let set = sets.iter().find(|s| s.0 == want).or_else(|| sets.first());
        let Some((name, ms, frames)) = set else { return };
        if *name != current {
            current = name;
            i = 0;
        }
        if let (Some(tray), Some(img)) = (app.tray_by_id("main"), frames.get(i % frames.len().max(1))) {
            let _ = tray.set_icon(Some(img.clone()));
        }
        // Trocar o ícone da bandeja custa caro: no máximo ~4 vezes por segundo. Nos estados
        // rápidos, pula quadros para manter o ritmo de verdade.
        // Parado ou dormindo: ainda mais calmo (2 por segundo).
        let min = if *name == "idle" || *name == "sleep" { 500 } else { MIN_MS };
        let step = ((min + ms - 1) / ms).max(1);
        i += step as usize;
        std::thread::sleep(Duration::from_millis(ms * step));
    }
}
