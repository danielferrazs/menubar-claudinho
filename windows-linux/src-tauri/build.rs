// Além do build do Tauri, gera a lista dos quadros da bandeja (tray/frames.json + tray/*.png),
// embutidos no executável. Os quadros são desenhados por tools/tray-frames.html.
use std::{env, fs, path::Path};

fn main() {
    tauri_build::build();

    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("tray");
    println!("cargo:rerun-if-changed={}", dir.display());
    let sets: serde_json::Value = serde_json::from_str(&fs::read_to_string(dir.join("frames.json")).unwrap()).unwrap();
    let mut code = String::from("pub static TRAY_FRAMES: &[(&str, u64, &[&[u8]])] = &[\n");
    for s in sets.as_array().unwrap() {
        let mood = s["mood"].as_str().unwrap();
        let count = s["count"].as_u64().unwrap();
        let ms = s["ms"].as_u64().unwrap();
        code += &format!("    (\"{mood}\", {ms}, &[\n");
        for i in 0..count {
            let f = dir.join(format!("{mood}-{i:02}.png"));
            code += &format!("        include_bytes!({:?}),\n", f.display().to_string());
        }
        code += "    ]),\n";
    }
    code += "];\n";
    fs::write(Path::new(&env::var("OUT_DIR").unwrap()).join("tray_frames.rs"), code).unwrap();
}
