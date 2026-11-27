//! Prévia da resposta no "Feito!": a primeira frase da última resposta do Claude na sessão
//! (porte de `firstSentence` da versão Mac). Lê só o fim do transcript, e guarda o resultado.

use crate::paths;
use serde_json::Value;
use std::collections::HashMap;
use std::io::{Read, Seek, SeekFrom};
use std::sync::Mutex;

static CACHE: Mutex<Option<HashMap<String, (u64, Option<String>)>>> = Mutex::new(None);

/// A primeira frase da última resposta escrita da sessão, se houver (depois do último prompt).
pub fn last_reply(session: &str) -> Option<String> {
    let meta = std::fs::read_to_string(paths::dir("meta").join(session)).ok()?;
    let path = meta.lines().next()?.trim().to_string();
    let len = std::fs::metadata(&path).ok()?.len();
    let mut cache = CACHE.lock().unwrap();
    let map = cache.get_or_insert_with(HashMap::new);
    if let Some((l, v)) = map.get(&path) {
        if *l == len { return v.clone(); }
    }
    let v = read_tail(&path, len).and_then(|t| scan(&t));
    map.insert(path, (len, v.clone()));
    v
}

fn read_tail(path: &str, len: u64) -> Option<String> {
    let mut f = std::fs::File::open(path).ok()?;
    let start = len.saturating_sub(512 * 1024);
    f.seek(SeekFrom::Start(start)).ok()?;
    let mut buf = Vec::new();
    f.read_to_end(&mut buf).ok()?;
    Some(String::from_utf8_lossy(&buf).into_owned())
}

/// De trás para frente: a primeira resposta com texto, parando no último prompt.
fn scan(text: &str) -> Option<String> {
    for line in text.lines().rev() {
        let Ok(o) = serde_json::from_str::<Value>(line) else { continue };
        if o["isSidechain"].as_bool() == Some(true) || o["isMeta"].as_bool() == Some(true) { continue; }
        let content = &o["message"]["content"];
        match o["type"].as_str() {
            Some("user") => {
                let prompt = match content {
                    Value::String(s) => !s.starts_with('<'),
                    Value::Array(a) => a.iter().any(|i| i["type"] == "text" && !i["text"].as_str().unwrap_or("").starts_with('<')),
                    _ => false,
                };
                if prompt { return None; }
            }
            Some("assistant") => {
                if let Value::Array(a) = content {
                    let t: Vec<&str> = a.iter().filter(|i| i["type"] == "text").filter_map(|i| i["text"].as_str()).collect();
                    let t = t.join("\n");
                    if !t.trim().is_empty() { return first_sentence(&t); }
                }
            }
            _ => {}
        }
    }
    None
}

/// Primeira linha de texto corrido (pula blocos de código, títulos e tabelas), sem markdown, até 70 caracteres.
pub fn first_sentence(text: &str) -> Option<String> {
    let mut in_code = false;
    let mut line = String::new();
    for raw in text.lines() {
        let l = raw.trim();
        if l.starts_with("```") { in_code = !in_code; continue; }
        if in_code || l.is_empty() || l.starts_with('#') || l.starts_with('|') { continue; }
        line = l.to_string();
        break;
    }
    for junk in ["**", "__", "`", "#"] { line = line.replace(junk, ""); }
    let line = line.trim_start_matches(|c| "-*>• ".contains(c)).to_string();
    let link = regex::Regex::new(r"\[([^\]]*)\]\([^)]*\)").unwrap();
    let mut line = link.replace_all(&line, "$1").to_string();
    if let Some(m) = regex::Regex::new(r"[.!?](\s|$)").unwrap().find(&line) {
        line.truncate(m.start() + 1);
    }
    let line = line.trim();
    if line.is_empty() { None } else { Some(crate::status::short(line, 70)) }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn sentences() {
        assert_eq!(first_sentence("**Pronto, rodando.** Mais coisas.").unwrap(), "Pronto, rodando.");
        assert_eq!(first_sentence("## Resumo\n\n- Corrigi o bug no `main.rs`. Depois.").unwrap(), "Corrigi o bug no main.rs.");
        assert_eq!(first_sentence("Veja [o PR](https://x.y/1) que abri! E mais.").unwrap(), "Veja o PR que abri!");
        assert_eq!(first_sentence("```\ncode\n```\nTudo certo por aqui").unwrap(), "Tudo certo por aqui");
    }
    #[test]
    fn stops_at_last_prompt() {
        let t = concat!(
            r#"{"type":"assistant","message":{"content":[{"type":"text","text":"Resposta antiga."}]}}"#, "\n",
            r#"{"type":"user","message":{"content":"novo prompt"}}"#, "\n");
        assert_eq!(scan(t), None);
        let t2 = concat!(
            r#"{"type":"user","message":{"content":"oi"}}"#, "\n",
            r#"{"type":"assistant","message":{"content":[{"type":"text","text":"Feito! Atualizei tudo."}]}}"#, "\n",
            r#"{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}"#, "\n");
        assert_eq!(scan(t2).unwrap(), "Feito!");
    }
}
