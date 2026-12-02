# Contrato entre as partes da versão Windows/Linux

Três partes conversam entre si. Este arquivo é a referência: **siga exatamente estes nomes e formatos**.

- **Desenho** — `src/mascot.js` (canvas). Porte de `macos/Sources/Mascot.swift`.
- **Núcleo** — `src-tauri/src/*.rs` (Rust). Porte de `macos/Sources/{main,Stats,Pet,Holidays,World,Extras}.swift`.
- **Janela** — `src/app.html`, `src/app-window.js`, `src/app-window.css`. Porte de `macos/Sources/{AppWindow,Animations}.swift`.

A versão Mac (`macos/`) é a referência de comportamento, textos e visual.

**Language / idioma:** every user-facing text exists in Portuguese (pt-BR) and English. The core sends texts
already in the language in use (`get_settings` → `lang`); the interface uses `L(pt, en)` from `src/i18n.js` and
`Intl` with `pt-BR` / `en-US` for numbers and dates. See section 5.

---

## 1. Cena (o que o desenho recebe)

`drawCentered(ctx, x, y, w, h, scene, { stayPut = true, light = false })` — já existe em `src/mascot.js`.

```js
scene = {
  mood: "idle" | "working" | "waiting" | "done",
  t: Number,              // segundos desde que entrou neste mood
  sleeping: Boolean,      // cochilando (zzz)
  dance: Number | null,   // segundos dentro da dança (null = não está dançando)
  danceStyle: Number,     // 0 balanço, 1 robô, 2 polichinelo, 3 moonwalk, 4 disco
  costume: null | "party" | "santa" | "straw" | "witch" | "crown" | "mask" | "bunny",
  accessories: [ "cap" | "beanie" | "headphones" | "flower" | "sunglasses" | "nerdGlasses" | "scarf" | "bowtie" ],
  special: null | "coffee" | "lunch" | "charge" | "facepalm",
  specialT: Number,       // segundos dentro do special
  rain: Boolean,          // guarda-chuva + gotas
  music: Boolean,         // balançando com notinhas
  sad: Boolean,           // com saudade (lágrima)
  sweat: Boolean,         // bateria baixa (gotinha)
  plain: Boolean,         // sem confete (ícones)
}
```

`mascot.js` também exporta: `danceDuration` (4.2) e `danceStyles` (5).

## 2. Status (evento `status`, emitido pelo núcleo; e o comando `get_status`)

```js
payload = {
  status: {
    mood, title, subtitle,          // textos já prontos, no idioma em uso (pt ou en)
    request: String | null,         // "$ npm test" quando o Claude pede permissão
    request_session: String | null,
    sleeping: Boolean,
    scene: {                        // NOVO: o que o desenho precisa além de mood/sleeping
      dance: null | { style: Number, since: Number },     // since = epoch em segundos
      special: null | { kind: String, since: Number },
      costume: String | null,
      accessories: [String],
      rain: Boolean, music: Boolean, sad: Boolean, sweat: Boolean, alert: Boolean,
    },
  },
  mood_since: Number,               // epoch em segundos
  pinned: Boolean,
}
```

Quem desenha monta a cena assim: `t = agora - mood_since`, `dance = agora - scene.dance.since`, `specialT = agora - scene.special.since`.
Quando há dança ou special com mensagem própria (data especial, conquista, café…), o núcleo já coloca o texto em `title`/`subtitle`.

## 3. Comandos (invoke) que o núcleo oferece à janela

| Comando | Argumentos | Retorno |
|---|---|---|
| `get_status` | — | payload acima |
| `get_stats` | — | `{ prompts, commands, failures, days: [String], promptsByDay: {dia: n}, workByDay: {dia: segundos}, promptsByHour: [24], promptsByDayProject: {dia: {projeto: n}}, lastPrompt: Number|null, streak, longestStreak, promptsToday, workToday }` (dias como `"AAAA-MM-DD"` locais) |
| `get_progress` | — | `{ xp, level, title, progress (0–1), nextLevelAt, pet: { energy, happiness, label, sad } }` |
| `get_achievements` | — | `[ { id, emoji, title, detail, unlockedAt: Number|null } ]` (as 38 da versão Mac) |
| `get_birthdays` | — | `[ { day, month, year: Number|null, name, relation } ]` |
| `save_birthdays` | `{ list }` | — (grava `~/.claude/claudebar/aniversarios.txt`, mesmo formato da versão Mac) |
| `get_holidays` | — | `{ today: { title, subtitle, costume } | null, next: { date: "AAAA-MM-DD", title, subtitle } | null }` |
| `get_settings` | — | `{ autoDance, breaks, sleep, battery, errors, approve, surprises, pet, weather, minis: Boolean…, floating: "auto"|"always"|"never", city: String, language: "auto"|"pt"|"en", lang: "pt"|"en" }` (`lang` = the language in use, with `auto` resolved) |
| `set_setting` | `{ key, value }` | — (`value` Boolean, ou String para `floating`/`city`/`language`) |
| `get_weather` | — | `{ status: "off"|"loading"|"ok"|"notFound"|"failed", place, temperature, kind: "rain"|"sun"|"cold"|"mild"|null, summary }` |
| `get_wardrobe` | — | `[ { id, name, slot: "head"|"face"|"neck", unlockHint, unlocked: Boolean, worn: Boolean } ]` |
| `set_outfit` | `{ slot, id: String|null }` | — |
| `dance` | — | — (próxima dança, como os 5 toques) |
| `preview_scene` | `{ scene, title, subtitle, seconds }` | — (mostra uma cena no painel/tirinha/bandeja por uns segundos; "Ver no Claudinho" da galeria) |
| `open_app_window` | — | — |
| `open_session` | — | `Boolean` (traz para a frente a janela da sessão mais recente, mesmo minimizada) |

Eventos extras: `stats` (quando as estatísticas ou os ajustes mudam, sem payload — a janela pede de novo).

## 4. Arquivos e dados

- Tudo em `~/.claude/claudebar/` (mesmos arquivos da versão Mac): `sessions/`, `activity/`, `errors/`, `requests/`, `answers/`, `meta/`, `limit`, `aniversarios.txt`.
- Ajustes, guarda-roupa, conquistas desbloqueadas, nível visto, danças vistas: `~/.claude/claudebar/claudinho-dados.json` (só da versão Windows/Linux).
- Estatísticas: lidas dos transcripts em `~/.claude/projects/**/*.jsonl`, como `Stats.swift`.

## 5. Language and region

- Setting `language` (saved in `claudinho-dados.json`): `"auto"` (default) | `"pt"` | `"en"`.
  `auto` → Portuguese when the system language starts with `pt`, English otherwise
  (Linux: `LC_ALL` / `LC_MESSAGES` / `LANG`; Windows: the display language).
- Region (`src-tauri/src/lang.rs`): from the system locale (`pt_BR.UTF-8`, `en-US`… → `BR`, `US`).
  It only decides **which** special days appear (Brazil only, everywhere except Brazil, US only); the texts follow the language.
- When `language` changes (`set_setting`), the core renames the tray menu items, recomputes the status and emits
  `status` and `stats`; windows call `get_settings` again and re-render with the new `lang`.
- Birthdays file: same name and format; the "yourself" line accepts `eu` or `me`.
