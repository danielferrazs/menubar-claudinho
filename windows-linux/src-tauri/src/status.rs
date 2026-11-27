//! Lê `~/.claude/claudebar/` e decide o que o Claudinho mostra (porte do StatusModel da versão Mac).

use crate::limit;
use crate::paths::{self, now};
use serde::Serialize;

#[derive(Clone)]
struct Session { id: String, state: String, since: f64, work: f64, updated: f64, tool: String }

#[derive(Serialize, Clone, PartialEq, Debug)]
pub struct Status {
    pub mood: String,             // idle | working | waiting | done
    pub title: String,
    pub subtitle: String,
    pub request: Option<String>,  // o que o Claude pede para fazer (Permitir / Negar)
    pub request_session: Option<String>,
    pub sleeping: bool,
    pub scene: Scene,             // o que o desenho precisa além de mood/sleeping (contrato, seção 2)
}

#[derive(Serialize, Clone, PartialEq, Debug)]
pub struct Timed<T> {
    #[serde(flatten)]
    pub what: T,
    pub since: f64,               // epoch em segundos
}

#[derive(Serialize, Clone, PartialEq, Debug)]
pub struct DanceStyle { pub style: u32 }

#[derive(Serialize, Clone, PartialEq, Debug)]
pub struct SpecialKind { pub kind: String }

#[derive(Serialize, Clone, PartialEq, Debug, Default)]
pub struct Scene {
    pub dance: Option<Timed<DanceStyle>>,
    pub special: Option<Timed<SpecialKind>>,
    pub costume: Option<String>,
    pub accessories: Vec<String>,
    pub rain: bool,
    pub music: bool,
    pub sad: bool,
    pub sweat: bool,
    pub alert: bool,
}

/// O que o núcleo sabe além dos arquivos das sessões.
pub struct Ctx {
    pub idle_for: f64,   // há quantos segundos está parado
    pub hour: u32,       // hora local (de madrugada ele cochila mais cedo)
    pub sleep: bool,     // ajuste "Cochilar quando parado"
    pub approve: bool,   // ajuste "Permitir e negar pelo Claudinho"
    pub pet_sad: bool,   // humor de bichinho ligado e com saudade
    pub now_playing: Option<String>,   // "Música — Artista" (ajuste "Dançar no ritmo da música")
}

const DONE_HOLD: f64 = 60.0;
const STALE_WORKING: f64 = 20.0 * 60.0;

/// As palavrinhas de quando ele está trabalhando (as mesmas da versão Mac).
const VERBS: [&str; 28] = [
    "Forjando", "Matutando", "Cozinhando", "Tramando", "Rabiscando", "Maquinando", "Bolando",
    "Garimpando", "Lapidando", "Ruminando", "Tricotando", "Cogitando", "Claudeando", "Fuçando",
    "Esculpindo", "Ponderando", "Burilando", "Martelando", "Costurando", "Pensando", "Marinando",
    "Remexendo", "Fermentando", "Arquitetando", "Destrinchando", "Engenhando", "Peneirando", "Moldando",
];

fn read_sessions() -> Vec<Session> {
    let dir = paths::dir("sessions");
    let t = now();
    let mut out = vec![];
    for e in std::fs::read_dir(&dir).into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        if name.starts_with('.') || name.ends_with(".tmp") { continue; }
        let Ok(s) = std::fs::read_to_string(e.path()) else { continue };
        let p: Vec<&str> = s.trim().splitn(5, ' ').collect();
        if p.len() < 4 { continue; }
        let (Ok(since), Ok(work), Ok(up)) = (p[1].parse::<f64>(), p[2].parse::<f64>(), p[3].parse::<f64>()) else { continue };
        if t - up > 12.0 * 3600.0 { let _ = std::fs::remove_file(e.path()); continue; }   // sessão abandonada
        out.push(Session { id: name, state: p[0].into(), since, work, updated: up, tool: p.get(4).unwrap_or(&"").to_string() });
    }
    out
}

fn read_lines(path: std::path::PathBuf) -> Vec<String> {
    std::fs::read_to_string(path).map(|s| s.lines().map(String::from).collect()).unwrap_or_default()
}

pub fn short(s: &str, n: usize) -> String {
    if s.chars().count() > n { format!("{}…", s.chars().take(n - 1).collect::<String>()) } else { s.to_string() }
}

pub fn label(tool: &str, detail: &str) -> String {
    let d = short(detail, 46);
    let or = |empty: &str, with: String| if d.is_empty() { empty.to_string() } else { with };
    match tool {
        "" => "Pensando".into(),
        "Bash" | "PowerShell" => or("Rodando um comando", format!("$ {d}")),
        "BashOutput" | "KillShell" => "Rodando um comando".into(),
        "Edit" | "MultiEdit" | "Write" | "NotebookEdit" => or("Editando arquivos", format!("Editando {d}")),
        "Read" => or("Lendo arquivos", format!("Lendo {d}")),
        "Grep" | "Glob" | "LS" => or("Buscando no código", format!("Buscando “{d}”")),
        "WebFetch" => or("Navegando na web", format!("Abrindo {d}")),
        "WebSearch" => or("Pesquisando na web", format!("Pesquisando “{d}”")),
        "Task" | "Agent" => or("Rodando um subagente", format!("Subagente: {d}")),
        "TodoWrite" => "Planejando".into(),
        t if t.starts_with("mcp__") => "Usando uma ferramenta".into(),
        t => t.into(),
    }
}

pub fn duration(s: f64) -> String {
    let s = s.max(0.0) as i64;
    if s < 60 { format!("{s}s") } else if s < 3600 { format!("{}m {}s", s / 60, s % 60) } else { format!("{}h {}m", s / 3600, s % 3600 / 60) }
}

/// Monta o status (sem as reações da personalidade). Devolve também quantas sessões trabalham agora.
pub fn compute(ctx: &Ctx) -> (Status, usize) {
    let t = now();
    let sessions = read_sessions();
    let waiting: Vec<&Session> = sessions.iter().filter(|s| s.state == "waiting").collect();
    let mut working: Vec<&Session> = sessions.iter().filter(|s| s.state == "working" && t - s.updated < STALE_WORKING).collect();
    let done: Vec<&Session> = sessions.iter().filter(|s| s.state == "done" && t - s.since < DONE_HOLD).collect();

    // Pedido de permissão mais antigo (o hook desiste depois de 25 s).
    let mut request: Option<(String, f64, String)> = None;
    let requests = if ctx.approve { std::fs::read_dir(paths::dir("requests")).ok() } else { None };
    for e in requests.into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        if name.ends_with(".tmp") { continue; }
        let l = read_lines(e.path());
        let Some(at) = l.first().and_then(|s| s.parse::<f64>().ok()) else { continue };
        if t - at > 30.0 { continue; }
        let lbl = label(l.get(1).map(|s| s.as_str()).unwrap_or(""), l.get(2).map(|s| s.as_str()).unwrap_or(""));
        if request.as_ref().map_or(true, |r| at < r.1) { request = Some((name, at, lbl)); }
    }

    let mk = |mood: &str, title: String, subtitle: String| Status {
        mood: mood.into(), title, subtitle,
        request: request.as_ref().map(|r| r.2.clone()), request_session: request.as_ref().map(|r| r.0.clone()), sleeping: false,
        scene: Scene::default(),
    };
    let n_working = working.len();

    if !waiting.is_empty() || request.is_some() {
        if let Some(r) = &request { return (mk("waiting", "Permitir?".into(), r.2.clone()), n_working); }
        let n = waiting.len();
        return (mk("waiting", "Precisa de você".into(),
                  if n > 1 { format!("{n} sessões pedindo permissão") } else { "O Claude está pedindo permissão".into() }), n_working);
    }
    if !working.is_empty() {
        working.sort_by(|a, b| b.updated.partial_cmp(&a.updated).unwrap());
        let s = working[0];
        let a = read_lines(paths::dir("activity").join(&s.id));
        let detail = if a.first().map(|x| x == &s.tool).unwrap_or(false) { a.get(1).cloned().unwrap_or_default() } else { String::new() };
        let mut sub = format!("{} · {}", label(&s.tool, &detail), duration(t - s.work));
        if working.len() > 1 { sub += &format!(" · {} sessões", working.len()); }
        let seed = (s.work as i64).rem_euclid(VERBS.len() as i64) as usize;
        let verb = VERBS[(seed + ((t - s.work) / 3.2) as usize * 11) % VERBS.len()];
        let dots = ".".repeat(((t * 2.5) as usize) % 4);
        return (mk("working", format!("{verb}{dots}"), sub), n_working);
    }
    if let Some(s) = done.iter().max_by(|a, b| a.since.partial_cmp(&b.since).unwrap()) {
        // Uma espiada na resposta do Claude; sem texto, o tempo que levou.
        let sub = if let Some(r) = crate::reply::last_reply(&s.id) { r }
            else if s.work > 0.0 && s.since > s.work { format!("Terminou em {}", duration(s.since - s.work)) } else { "Tudo pronto".into() };
        return (mk("done", "Feito!".into(), sub), n_working);
    }
    // Parado: dormindo? sem limite de uso? com saudade? ou só esperando.
    let limited = limit::current();   // "Sem limite de uso" vence o cochilo
    if ctx.sleep && limited.is_none() && ctx.now_playing.is_none() && (ctx.idle_for > 600.0 || (ctx.hour < 6 && ctx.idle_for > 60.0)) {
        let mut st = mk("idle", "Dormindo".into(), "zzz… manda um prompt pra me acordar".into());
        st.sleeping = true;
        return (st, n_working);
    }
    if let Some(l) = limited {
        let title = if l.week { "Sem limite na semana" } else { "Sem limite de uso" };
        return (mk("idle", title.into(), limit::back_in(l.until, t)), n_working);
    }
    if let Some(song) = &ctx.now_playing {
        let mut st = mk("idle", "Curtindo".into(), format!("♪ {}", short(song, 48)));
        st.scene.music = true;
        return (st, n_working);
    }
    if ctx.pet_sad {
        let mut st = mk("idle", "Com saudade".into(), "Tô com fome de prompt 🥺".into());
        st.scene.sad = true;
        return (st, n_working);
    }
    (mk("idle", "Pronto".into(), "Esperando seu prompt".into()), n_working)
}

/// Responde ao pedido de permissão: "allow", "deny" ou "dialog" (deixa para o pedido normal).
pub fn answer(session: &str, value: &str) {
    paths::write_atomic(&paths::dir("answers").join(session), value);
    let _ = std::fs::remove_file(paths::dir("requests").join(session));
}
