//! Onde ficam os arquivos compartilhados entre o hook e o app (mesmo formato da versão Mac).

use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

/// `~/.claude/claudebar`
pub fn base() -> PathBuf {
    home().join(".claude").join("claudebar")
}

pub fn dir(name: &str) -> PathBuf {
    base().join(name)
}

pub fn now() -> f64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs_f64()).unwrap_or(0.0)
}

/// Escreve de forma atômica (arquivo temporário + rename), como o hook da versão Mac.
pub fn write_atomic(path: &PathBuf, contents: &str) {
    if let Some(parent) = path.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    let tmp = path.with_extension("tmp");
    if std::fs::write(&tmp, contents).is_ok() {
        let _ = std::fs::rename(&tmp, path);
    }
}

/// O app grava um "sinal de vida" a cada 2 s; o hook só espera Permitir/Negar se ele estiver vivo.
pub fn heartbeat_file() -> PathBuf {
    base().join("claudinho-alive")
}

pub fn app_alive() -> bool {
    std::fs::read_to_string(heartbeat_file())
        .ok()
        .and_then(|s| s.trim().parse::<f64>().ok())
        .map(|t| now() - t < 6.0)
        .unwrap_or(false)
}

/// A pasta de casa (o `HOME`; nos testes, uma pasta temporária).
pub fn home() -> PathBuf {
    dirs::home_dir().unwrap_or_else(|| PathBuf::from("."))
}

/// Os transcripts do Claude Code: `~/.claude/projects`.
pub fn projects_dir() -> PathBuf {
    home().join(".claude").join("projects")
}

/// Ajustes, guarda-roupa, conquistas… (só da versão Windows/Linux).
pub fn data_file() -> PathBuf {
    base().join("claudinho-dados.json")
}

/// `~/.claude/claudebar/aniversarios.txt` (mesmo formato da versão Mac).
pub fn birthdays_file() -> PathBuf {
    base().join("aniversarios.txt")
}
