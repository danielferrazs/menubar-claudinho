// A janela do Claudinho (Início · Animações · Guarda-roupa · Aniversários · Conquistas · Ajustes).
// Porte de macos/Sources/AppWindow.swift; conversa com o núcleo só pelo que está em docs/CONTRATO.md.
import { drawCentered, danceDuration } from "./mascot.js";
import { groups, groupName, items as catalog, baseScene } from "./app-catalog.js";
import { L, setLang, getLang, locale } from "./i18n.js";

const T = window.__TAURI__;
const call = (cmd, args) => Promise.resolve()
  .then(() => T.core.invoke(cmd, args))
  .catch((e) => { console.warn(`[claudinho] ${cmd} failed:`, e); return null; });

const $ = (sel, root = document) => root.querySelector(sel);
const content = $("#content");
const scroller = $("#scroll");
const dark = matchMedia("(prefers-color-scheme: dark)");

// ---------------------------------------------------------------- dados

const data = {
  status: { status: { mood: "idle", title: "", subtitle: "", sleeping: false, scene: {} }, mood_since: Date.now() / 1000, pinned: false },
  stats: null, progress: null, achievements: [], birthdays: [], holidays: null, settings: {}, weather: null, wardrobe: [],
};

const fetchers = {
  stats: () => call("get_stats"),
  progress: () => call("get_progress"),
  achievements: () => call("get_achievements"),
  birthdays: () => call("get_birthdays"),
  holidays: () => call("get_holidays"),
  settings: () => call("get_settings"),
  weather: () => call("get_weather"),
  wardrobe: () => call("get_wardrobe"),
};

/** Busca de novo o que a seção precisa; devolve true se algo mudou. */
async function load(keys) {
  const results = await Promise.all(keys.map((k) => fetchers[k]()));
  let changed = false;
  keys.forEach((k, i) => {
    const v = results[i];
    if (v == null) return;
    if (JSON.stringify(v) !== JSON.stringify(data[k])) { data[k] = v; changed = true; }
  });
  if (keys.includes("settings") && data.settings?.lang && setLang(data.settings.lang)) langChanged = true;
  return changed;
}

// O idioma mudou (nos Ajustes, ou "auto" resolveu diferente): busca os textos do núcleo de novo e redesenha tudo.
let langChanged = false;
async function applyLanguage() {
  if (!langChanged) return false;
  langChanged = false;
  renderNav();
  const sec = current;
  await load(sec.needs);
  if (sec.id === "aniversarios") editing = null;
  if (sec === current) current.render();
  call("get_status").then(applyStatus);
  return true;
}

// ---------------------------------------------------------------- utilidades

const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const num = (n) => Number(n || 0).toLocaleString(locale());
const pad = (n) => String(n).padStart(2, "0");
const dayKey = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const parseDay = (s) => { const [y, m, d] = s.split("-").map(Number); return new Date(y, m - 1, d); };
const startOfDay = (d) => new Date(d.getFullYear(), d.getMonth(), d.getDate());
const daysBetween = (a, b) => Math.round((startOfDay(b) - startOfDay(a)) / 86400000);
/** "janeiro"… / "January"… */
const monthNames = () => Array.from({ length: 12 }, (_, i) => new Date(2000, i, 1).toLocaleDateString(locale(), { month: "long" }));
const weekNames = () => L("seg ter qua qui sex sáb dom", "Mon Tue Wed Thu Fri Sat Sun").split(" ");
/** "29 de novembro" / "November 29" */
const dayMonth = (d) => d.toLocaleDateString(locale(), { day: "numeric", month: "long" });
const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);
const plural = (n, one, many) => (n === 1 ? one : many);

function hours(secs) {
  const m = Math.floor((secs || 0) / 60);
  if (getLang() === "en") return m < 60 ? `${m}m` : `${Math.floor(m / 60)}h ${pad(m % 60)}m`;
  return m < 60 ? `${m}min` : `${Math.floor(m / 60)}h${pad(m % 60)}`;
}

/** Segunda-feira da semana de `d`, mais `weeks` semanas. */
function monday(d = new Date(), weeks = 0) {
  const x = startOfDay(d);
  x.setDate(x.getDate() - ((x.getDay() + 6) % 7) + weeks * 7);
  return x;
}
function weekDays(weeksAgo) {
  const m = monday(new Date(), -weeksAgo);
  return Array.from({ length: 7 }, (_, i) => { const d = new Date(m); d.setDate(m.getDate() + i); return dayKey(d); });
}

function when(dateStr) {
  const d = parseDay(dateStr);
  const days = daysBetween(new Date(), d);
  const f = dayMonth(d);
  if (days === 0) return `${L("Hoje", "Today")}, ${f}`;
  return days === 1 ? `${L("Amanhã", "Tomorrow")}, ${f}` : `${f} · ${L(`em ${days} dias`, `in ${days} days`)}`;
}

const bar = (v, cls = "") => `<div class="bar ${cls}"><i style="width:${(Math.max(0, Math.min(1, v || 0)) * 100).toFixed(1)}%"></i></div>`;
const title = (t, sub) => `<div class="page-title"><h1>${esc(t)}</h1><p>${esc(sub)}</p></div>`;

// Ícones simples, no traço do SF Symbols.
const svg = (d) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const icons = {
  home: svg('<path d="M3 10.5 12 3l9 7.5"/><path d="M5 9v11h14V9"/><path d="M10 20v-6h4v6"/>'),
  sparkles: svg('<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z"/><path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z"/>'),
  shirt: svg('<path d="M8 3 3 6l2 5 3-1v11h8V10l3 1 2-5-5-3c-.5 1.5-2 2.5-4 2.5S8.5 4.5 8 3z"/>'),
  gift: svg('<rect x="3" y="8" width="18" height="4" rx="1"/><path d="M5 12v9h14v-9"/><path d="M12 8v13"/><path d="M12 8c-1.5-3-5-4-5-1.5S10 8 12 8zm0 0c1.5-3 5-4 5-1.5S14 8 12 8z"/>'),
  trophy: svg('<path d="M8 4h8v5a4 4 0 0 1-8 0z"/><path d="M8 6H4.5a3 3 0 0 0 3.5 4"/><path d="M16 6h3.5a3 3 0 0 1-3.5 4"/><path d="M12 13v4"/><path d="M8 21h8"/><path d="M9 17h6v4H9z"/>'),
  sliders: svg('<path d="M4 6h10"/><path d="M18 6h2"/><circle cx="16" cy="6" r="2"/><path d="M4 12h2"/><path d="M10 12h10"/><circle cx="8" cy="12" r="2"/><path d="M4 18h10"/><path d="M18 18h2"/><circle cx="16" cy="18" r="2"/>'),
  flame: svg('<path d="M12 21c-4 0-7-2.8-7-6.5 0-3 2-5 3.5-6.5.2 1.8 1.2 3 2.5 3.5C11 8 12 5 14.5 3c.3 3 4.5 5.5 4.5 11 0 4-3 7-7 7z" fill="currentColor"/>'),
  bubble: svg('<path d="M4 5h16v11H9l-5 4z" fill="currentColor"/>'),
  terminal: svg('<rect x="3" y="4" width="18" height="16" rx="2.5" fill="currentColor"/><path d="m7 9 3 3-3 3M12 15h5" stroke="var(--card)"/>'),
  clock: svg('<circle cx="12" cy="12" r="9" fill="currentColor"/><path d="M12 7v5l3 2" stroke="var(--card)"/>'),
  pencil: svg('<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>'),
  trash: svg('<path d="M4 7h16"/><path d="M10 11v6M14 11v6"/><path d="M6 7l1 13h10l1-13"/><path d="M9 7V4h6v3"/>'),
};

// ---------------------------------------------------------------- o Claudinho ao vivo

/** A cena do momento, montada a partir do evento `status` (seção 2 do contrato). */
function liveScene() {
  const p = data.status || {};
  const s = p.status || {};
  const sc = s.scene || {};
  const now = Date.now() / 1000;
  let dance = sc.dance ? now - sc.dance.since : null;
  if (dance != null && (dance < 0 || dance > danceDuration)) dance = null;
  return baseScene({
    mood: s.mood || "idle", t: Math.max(0, now - (p.mood_since || now)), sleeping: !!s.sleeping,
    dance, danceStyle: sc.dance?.style ?? 0,
    costume: sc.costume ?? null, accessories: sc.accessories ?? [],
    special: sc.special?.kind ?? null, specialT: sc.special ? Math.max(0, now - sc.special.since) : 0,
    rain: !!sc.rain, music: !!sc.music, sad: !!sc.sad, sweat: !!sc.sweat, alert: !!sc.alert,
  });
}

const statusTitle = () => (data.status?.status?.title || "").replace(/^\.+|\.+$/g, "");
const statusSubtitle = () => data.status?.status?.subtitle || "";

// Um só laço desenha todos os canvases da tela: no máximo 30 quadros por segundo, só com a janela visível,
// e só os que estão à vista. data-live = o Claudinho de agora; data-anim = item da galeria; data-thumb = peça.
let galleryStart = performance.now(), lastFrame = 0;
const catalogById = Object.fromEntries(catalog.map((i) => [i.id, i]));

function fitCanvas(cv) {
  const dpr = window.devicePixelRatio || 1;
  const w = cv.clientWidth, h = cv.clientHeight;
  if (!w || !h) return null;
  const W = Math.round(w * dpr), H = Math.round(h * dpr);
  if (cv.width !== W || cv.height !== H) { cv.width = W; cv.height = H; cv._key = null; }
  const ctx = cv.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w, h };
}

function paint(cv, scene, light, inset = 0) {
  const f = fitCanvas(cv);
  if (!f) return;
  f.ctx.clearRect(0, 0, f.w, f.h);
  try {
    drawCentered(f.ctx, inset, inset, f.w - inset * 2, f.h - inset * 2, scene, { stayPut: true, light });
  } catch (e) {
    if (!cv._warned) { console.warn("[claudinho] drawing failed:", e); cv._warned = true; }
  }
}

function frame(ts) {
  requestAnimationFrame(frame);
  if (document.visibilityState !== "visible" || ts - lastFrame < 33) return;
  lastFrame = ts;
  const light = !dark.matches;
  const view = scroller.getBoundingClientRect();
  let live = null;
  for (const cv of document.querySelectorAll("canvas[data-live], canvas[data-anim], canvas[data-thumb]")) {
    const r = cv.getBoundingClientRect();
    if (r.bottom < view.top || r.top > view.bottom || r.width === 0) continue;
    if (cv.dataset.thumb != null) {
      const key = `${cv.dataset.thumb}|${light}|${cv.width}`;
      if (cv._key === key) continue;
      paint(cv, baseScene({ t: 0.3, accessories: [cv.dataset.thumb] }), light);
      cv._key = `${cv.dataset.thumb}|${light}|${cv.width}`;
    } else if (cv.dataset.anim != null) {
      const item = catalogById[cv.dataset.anim];
      if (item) paint(cv, item.make(((ts - galleryStart) / 1000) % item.loop), light, 4);
    } else {
      live = live || liveScene();
      paint(cv, live, light);
    }
  }
}

// ---------------------------------------------------------------- navegação

// Os ids das seções (e da URL, #ajustes…) ficam em português; os nomes seguem o idioma.
const sections = [
  { id: "inicio", names: ["Início", "Home"], icon: icons.home, needs: ["stats", "progress", "achievements", "holidays", "settings", "weather"], render: renderHome },
  { id: "animacoes", names: ["Animações", "Animations"], icon: icons.sparkles, needs: [], render: renderAnimations },
  { id: "guarda-roupa", names: ["Guarda-roupa", "Wardrobe"], icon: icons.shirt, needs: ["wardrobe", "progress"], render: renderWardrobe },
  { id: "aniversarios", names: ["Aniversários", "Birthdays"], icon: icons.gift, needs: ["birthdays"], render: renderBirthdays },
  { id: "conquistas", names: ["Conquistas", "Achievements"], icon: icons.trophy, needs: ["achievements"], render: renderAchievements },
  { id: "ajustes", names: ["Ajustes", "Settings"], icon: icons.sliders, needs: ["settings", "weather"], render: renderSettings },
];
let current = sections[0];

function renderNav() {
  $("#nav").innerHTML = sections.map((s) =>
    `<button class="nav-item ${s.id === current.id ? "on" : ""}" data-section="${s.id}">${s.icon}<span>${L(...s.names)}</span></button>`).join("");
}
renderNav();
$("#nav").addEventListener("click", (e) => {
  const b = e.target.closest("[data-section]");
  if (b) go(b.dataset.section);
});

async function go(id, { keepScroll = false } = {}) {
  current = sections.find((s) => s.id === id) || sections[0];
  try { localStorage.setItem("claudinho.section", current.id); } catch {}
  if (location.hash.slice(1) !== current.id) history.replaceState(null, "", `#${current.id}`);
  document.querySelectorAll(".nav-item").forEach((b) => b.classList.toggle("on", b.dataset.section === current.id));
  await load(current.needs);
  current.render();
  if (!keepScroll) scroller.scrollTop = 0;
}

// ---------------------------------------------------------------- Início

function renderHome() {
  const s = data.stats || { prompts: 0, commands: 0, days: [], promptsByDay: {}, workByDay: {}, promptsByHour: Array(24).fill(0), promptsByDayProject: {}, streak: 0, longestStreak: 0, promptsToday: 0, workToday: 0 };
  const chill = L("De boa", "Chilling");
  const p = data.progress || { xp: 0, level: 1, title: L("Novato", "Rookie"), progress: 0, nextLevelAt: 100, pet: { energy: 0, happiness: 0, label: chill } };
  const pet = p.pet || { energy: 0, happiness: 0, label: chill };
  const hol = data.holidays || {};
  const set = data.settings || {};
  const w = data.weather;
  const ach = data.achievements || [];
  const unlocked = ach.filter((a) => a.unlockedAt != null).length;
  const hr = new Date().getHours();
  const greeting = hr < 12 ? L("Bom dia", "Good morning") : hr < 18 ? L("Boa tarde", "Good afternoon") : L("Boa noite", "Good evening");
  const today = cap(new Date().toLocaleDateString(locale(), { weekday: "long", day: "numeric", month: "long" }));
  const weekWork = weekDays(0).reduce((a, k) => a + (s.workByDay?.[k] || 0), 0);
  const days = s.days?.length || 0;
  const weatherLine = set.weather && w?.status === "ok"
    ? `<div class="weather">${esc(w.summary)} ${L("em", "in")} ${esc((w.place || "").split(",")[0])}</div>` : "";

  const tile = (icon, value, label, detail) => `<div class="card tile">${icon}<div class="value">${esc(value)}</div><div class="label">${esc(label)}</div><div class="detail">${esc(detail)}</div></div>`;

  content.innerHTML = `
    <div class="home-head">
      ${title(`${greeting}!`, today)}
      <div class="level">
        <div class="name">${L("Nível", "Level")} ${p.level} · ${esc(p.title)}</div>
        ${bar(p.progress)}
        <small>${num(p.xp)} XP · ${L(`faltam ${num(Math.max(0, p.nextLevelAt - p.xp))} pro nível ${p.level + 1}`,
          `${num(Math.max(0, p.nextLevelAt - p.xp))} to level ${p.level + 1}`)}</small>
      </div>
    </div>
    <div class="stack">
      ${hol.today ? `
        <div class="card today">
          <div><span class="eyebrow clay">${L("Hoje", "Today")}</span><span class="title">${esc(hol.today.title)}</span><span class="sub">${esc(hol.today.subtitle)}</span></div>
          <button class="btn" data-action="dance">${L("Dançar 🕺", "Dance 🕺")}</button>
        </div>` : ""}
      <div class="card now">
        <canvas data-live></canvas>
        <div class="texts">
          <span class="eyebrow">${L("Agora", "Now")}</span>
          <b id="now-title">${esc(statusTitle())}</b>
          <span class="sub" id="now-sub">${esc(statusSubtitle())}</span>
          ${weatherLine}
        </div>
        <div class="divider"></div>
        <div class="pet">
          <b>${esc(set.pet === false ? chill : pet.label)}</b>
          <div class="line"><span>❤️</span>${bar(pet.happiness / 100)}</div>
          <div class="line"><span>⚡</span>${bar(pet.energy / 100, "gold")}</div>
        </div>
      </div>

      <div class="section-label">${L("Números", "Numbers")}</div>
      <div class="grid4">
        ${tile(icons.flame, String(s.streak), L(plural(s.streak, "dia seguido", "dias seguidos"), plural(s.streak, "day in a row", "days in a row")),
          L(`recorde: ${s.longestStreak} ${plural(s.longestStreak, "dia", "dias")}`, `record: ${s.longestStreak} ${plural(s.longestStreak, "day", "days")}`))}
        ${tile(icons.bubble, num(s.prompts), "prompts", `${num(s.promptsToday)} ${L("hoje", "today")}`)}
        ${tile(icons.terminal, num(s.commands), L("comandos rodados", "commands run"),
          L(`em ${num(days)} ${plural(days, "dia", "dias")} de uso`, `over ${num(days)} ${plural(days, "day", "days")} of use`))}
        ${tile(icons.clock, hours(s.workToday), L("o Claude trabalhou hoje", "Claude worked today"), `${hours(weekWork)} ${L("na semana", "this week")}`)}
      </div>

      <div class="section-label">${L("Histórico", "History")}</div>
      <div class="card">
        <div class="heat-head">
          <b>${L("Seu uso nos últimos 12 meses", "Your usage over the last 12 months")}</b>
          <small>${L("menos", "less")}</small>${[0, 1, 2, 3, 4].map((i) => `<i class="l${i}"></i>`).join("")}<small>${L("mais", "more")}</small>
        </div>
        ${heatmap(s.promptsByDay || {})}
      </div>
      ${weekCard(s)}

      <div class="section-label">${L("Em breve", "Coming up")}</div>
      <div class="row soon">
        <div class="card">
          <span class="eyebrow">${L("Próxima data especial", "Next special day")}</span>
          ${hol.next ? `<h3>${esc(hol.next.title)}</h3><span class="sub">${esc(when(hol.next.date))}</span>` : `<span class="sub">—</span>`}
        </div>
        <div class="card">
          <span class="eyebrow">${L("Conquistas", "Achievements")}</span>
          <h3>${L(`${unlocked} de ${ach.length} desbloqueadas`, `${unlocked} of ${ach.length} unlocked`)}</h3>
          ${bar(unlocked / Math.max(1, ach.length))}
        </div>
      </div>
    </div>`;
}

/** "29 de nov" / "Nov 29" */
function shortDay(d) {
  if (getLang() === "en") return d.toLocaleDateString("en-US", { month: "short", day: "numeric" });
  return `${d.getDate()} de ${monthNames()[d.getMonth()].slice(0, 3)}`;
}

function heatmap(byDay) {
  const weeks = 52;
  const first = monday(new Date(), -(weeks - 1));
  const today = new Date();
  const level = (n) => (n === 0 ? 0 : n < 10 ? 1 : n < 25 ? 2 : n < 45 ? 3 : 4);
  let cells = "";
  for (let i = 0; i < weeks * 7; i++) {
    const d = new Date(first); d.setDate(first.getDate() + i);
    const n = byDay[dayKey(d)] || 0;
    const label = `${shortDay(d)}: ${num(n)} ${plural(n, "prompt", "prompts")}`;
    cells += d > today ? `<i class="future"></i>` : `<i class="l${level(n)}" title="${label}"></i>`;
  }
  return `<div class="heat">${cells}</div>`;
}

/** 15 → "15h" / "3 PM" */
function hourLabel(h) {
  if (getLang() !== "en") return `${h}h`;
  return new Date(2000, 0, 1, h).toLocaleTimeString("en-US", { hour: "numeric" });
}

function weekCard(s) {
  const thisWeek = weekDays(0), lastWeek = weekDays(1);
  const counts = thisWeek.map((k) => s.promptsByDay?.[k] || 0);
  const total = counts.reduce((a, b) => a + b, 0);
  const prev = lastWeek.reduce((a, k) => a + (s.promptsByDay?.[k] || 0), 0);
  const maxC = Math.max(1, ...counts);
  const best = counts.indexOf(Math.max(...counts));
  const byHour = s.promptsByHour || [];
  const hour = byHour.length ? byHour.indexOf(Math.max(...byHour)) : 0;
  const projects = {};
  for (const k of thisWeek) {
    for (const [name, n] of Object.entries(s.promptsByDayProject?.[k] || {})) {
      const key = name.startsWith("scratch-") ? L("Sem pasta", "No folder") : name;
      projects[key] = (projects[key] || 0) + n;
    }
  }
  const top = Object.entries(projects).sort((a, b) => b[1] - a[1]).slice(0, 3);
  const diff = prev === 0 ? null : Math.round(((total - prev) / prev) * 100);
  const work = thisWeek.reduce((a, k) => a + (s.workByDay?.[k] || 0), 0);
  const fact = (label, value) => `<div class="fact"><small>${label}</small><b>${esc(value)}</b></div>`;

  return `
    <div class="card">
      <div class="week-head">
        <h3>${L("Sua semana", "Your week")}</h3>
        ${diff == null ? "" : `<span class="diff ${diff >= 0 ? "up" : ""}">${diff >= 0 ? `▲ ${diff}%` : `▼ ${-diff}%`} ${L("vs semana passada", "vs last week")}</span>`}
      </div>
      <div class="week-cols">
        <div>
          <span class="eyebrow">${L("Por dia", "By day")}</span>
          <div class="days">
            ${counts.map((n, i) => `<div title="${num(n)} ${plural(n, "prompt", "prompts")}"><i class="${n ? "on" : ""}" style="height:${Math.max(4, (64 * n) / maxC)}px"></i><span>${weekNames()[i]}</span></div>`).join("")}
          </div>
        </div>
        <div>
          <span class="eyebrow">${L("Destaques", "Highlights")}</span>
          <div class="facts">
            ${fact("Prompts", num(total))}${fact(L("Claude trabalhou", "Claude worked"), hours(work))}
            ${fact(L("Dia mais ativo", "Busiest day"), counts[best] > 0 ? weekNames()[best] : "—")}${fact(L("Horário favorito", "Favorite time"), hourLabel(hour))}
          </div>
        </div>
        <div>
          <span class="eyebrow">${L("Projetos", "Projects")}</span>
          ${top.length ? top.map(([n, c]) => `<div class="proj"><b title="${esc(n)}">${esc(n)}</b><span>${num(c)} ${plural(c, "prompt", "prompts")}</span></div>`).join("") : `<span class="muted">—</span>`}
        </div>
      </div>
    </div>`;
}

// ---------------------------------------------------------------- Animações

const playing = new Map();   // id → timer do "Tocando no Claudinho…"
const showText = () => L("Ver no Claudinho", "Show on Claudinho");
const playingText = () => L("Tocando no Claudinho…", "Playing on Claudinho…");

function renderAnimations() {
  galleryStart = performance.now();
  content.innerHTML = `
    ${title(L("Animações", "Animations"), L("Tudo o que o Claudinho sabe fazer. Toque em “Ver no Claudinho” para ver lá.",
      "Everything Claudinho can do. Tap “Show on Claudinho” to see it there."))}
    ${groups.map((g) => `
      <h2>${esc(groupName(g))}</h2>
      <div class="grid3" style="margin:10px 0 8px">
        ${catalog.filter((i) => i.group === g).map((i) => `
          <div class="card anim">
            <canvas data-anim="${i.id}"></canvas>
            <b>${esc(i.title)}</b>
            <div class="detail">${esc(i.detail)}</div>
            <button class="link" data-action="preview" data-id="${i.id}">${playing.has(i.id) ? playingText() : showText()}</button>
          </div>`).join("")}
      </div>`).join("")}`;
}

function preview(id, button) {
  const item = catalogById[id];
  if (!item) return;
  const seconds = Math.max(4, Math.min(item.loop, 8));
  call("preview_scene", { scene: item.make(0), title: item.status.title, subtitle: item.status.subtitle, seconds });
  clearTimeout(playing.get(id));
  button.textContent = playingText();
  playing.set(id, setTimeout(() => {
    playing.delete(id);
    const b = $(`[data-action="preview"][data-id="${id}"]`);
    if (b) b.textContent = showText();
  }, Math.max(6, seconds) * 1000));
}

// ---------------------------------------------------------------- Guarda-roupa

const slots = [["head", ["Cabeça", "Head"]], ["face", ["Rosto", "Face"]], ["neck", ["Pescoço", "Neck"]]];

function renderWardrobe() {
  const list = data.wardrobe || [];
  const p = data.progress || { level: 1, title: L("Novato", "Rookie") };
  const worn = slots.map(([s]) => list.find((a) => a.slot === s && a.worn)).filter(Boolean);
  content.innerHTML = `
    ${title(L("Guarda-roupa", "Wardrobe"), L("Vista o Claudinho. Peças novas aparecem com os níveis e as conquistas. Em datas especiais, a fantasia do dia vai por cima.",
      "Dress up Claudinho. New pieces show up with levels and achievements. On special days, the costume of the day goes on top."))}
    <div class="stack">
      <div class="card wearing">
        <canvas data-live></canvas>
        <div>
          <span class="eyebrow">${L("Vestindo agora", "Wearing now")}</span>
          <b>${worn.length ? worn.map((a) => esc(a.name)).join(" · ") : L("Nada, só o charme", "Nothing, just charm")}</b>
          <small>${L("Nível", "Level")} ${p.level} · ${esc(p.title)}</small>
        </div>
      </div>
      ${slots.map(([slot, name]) => `
        <h2 style="margin-top:6px">${L(...name)}</h2>
        <div class="grid4">
          ${list.filter((a) => a.slot === slot).map((a) => `
            <button class="piece ${a.worn ? "on" : ""} ${a.unlocked ? "" : "locked"}" data-action="wear" data-slot="${slot}" data-id="${esc(a.id)}"
              ${a.unlocked ? "" : 'aria-disabled="true"'} aria-pressed="${a.worn}">
              <canvas data-thumb="${esc(a.id)}"></canvas>
              <b>${esc(a.name)}</b>
              <small>${a.unlocked ? (a.worn ? L("Vestindo ✓", "Wearing ✓") : L("Toque para vestir", "Tap to wear")) : `🔒 ${esc(a.unlockHint)}`}</small>
            </button>`).join("")}
        </div>`).join("")}
    </div>`;
}

async function wear(slot, id) {
  const piece = (data.wardrobe || []).find((a) => a.id === id);
  if (!piece || !piece.unlocked) return;
  const next = piece.worn ? null : id;
  // Mostra na hora; o evento `status` confirma logo depois.
  data.wardrobe.forEach((a) => { if (a.slot === slot) a.worn = a.id === next; });
  const sc = data.status?.status?.scene;
  if (sc) sc.accessories = data.wardrobe.filter((a) => a.worn).map((a) => a.id);
  renderWardrobe();
  await call("set_outfit", { slot, id: next });
  await load(["wardrobe"]);
  if (current.id === "guarda-roupa") renderWardrobe();
}

// ---------------------------------------------------------------- Aniversários

let editing = null;   // índice em data.birthdays do que está sendo editado

// A linha "você mesmo" do arquivo: "eu" ou "me".
const isMe = (b) => ["eu", "me"].includes((b.name || "").trim().toLowerCase());
function daysUntil(b) {
  const today = startOfDay(new Date());
  for (const y of [today.getFullYear(), today.getFullYear() + 1]) {
    const d = new Date(y, b.month - 1, b.day);
    if (d.getMonth() === b.month - 1 && d >= today) return daysBetween(today, d);
  }
  return 0;
}

function renderBirthdays() {
  content.innerHTML = `
    ${title(L("Aniversários", "Birthdays"), L("No dia, o Claudinho põe chapéu de festa e dança pra lembrar você.",
      "On the day, Claudinho puts on a party hat and dances to remind you."))}
    <div class="stack">
      <div class="card form">
        <h3 id="bd-heading">${L("Adicionar", "Add")}</h3>
        <div class="line">
          <input type="text" id="bd-name" placeholder="${L("Nome", "Name")}" autocomplete="off">
          <input type="text" id="bd-rel" placeholder="${L("Parentesco (opcional)", "Relation (optional)")}" autocomplete="off">
        </div>
        <div class="line">
          <select id="bd-day" class="day" aria-label="${L("Dia", "Day")}">${Array.from({ length: 31 }, (_, i) => `<option value="${i + 1}">${i + 1}</option>`).join("")}</select>
          <select id="bd-month" class="month" aria-label="${L("Mês", "Month")}">${monthNames().map((m, i) => `<option value="${i + 1}">${esc(m)}</option>`).join("")}</select>
          <input type="text" id="bd-year" class="year" placeholder="${L("Ano (opcional)", "Year (optional)")}" inputmode="numeric" maxlength="4" autocomplete="off">
          <label class="check"><input type="checkbox" id="bd-me"> ${L("É o meu", "It's mine")}</label>
          <span class="spacer"></span>
          <button class="btn plain" id="bd-cancel" data-action="bd-cancel" hidden>${L("Cancelar", "Cancel")}</button>
          <button class="btn" id="bd-save" data-action="bd-save" disabled>${L("Adicionar", "Add")}</button>
        </div>
      </div>
      <div class="stack" id="bd-list"></div>
    </div>`;
  renderBirthdayList();
}

function renderBirthdayList() {
  const el = $("#bd-list");
  if (!el) return;
  const list = (data.birthdays || []).map((b, i) => ({ b, i, until: daysUntil(b) })).sort((x, y) => x.until - y.until);
  if (!list.length) { el.innerHTML = `<div class="empty">${L("Nenhum aniversário ainda.", "No birthdays yet.")}</div>`; return; }
  el.innerHTML = list.map(({ b, i, until }) => {
    const me = isMe(b);
    const line = [dayMonth(new Date(2000, Math.max(0, Math.min(11, b.month - 1)), b.day))];
    if (b.relation) line.push(b.relation);
    if (b.year) {
      const age = new Date(Date.now() + until * 86400000).getFullYear() - b.year;
      if (age > 0) line.push(until === 0 ? L(`faz ${age} anos`, `turns ${age} today`) : L(`vai fazer ${age}`, `turning ${age}`));
    }
    const pill = until === 0 ? L("Hoje! 🎉", "Today! 🎉") : until === 1 ? L("Amanhã", "Tomorrow") : L(`em ${until} dias`, `in ${until} days`);
    return `
      <div class="card bday">
        <span class="emoji">${me ? "🥳" : "🎂"}</span>
        <div class="who"><b>${me ? L("Você", "You") : esc(b.name)}</b><small>${esc(line.join(" · "))}</small></div>
        <span class="pill ${until <= 7 ? "soon" : ""}">${pill}</span>
        <button class="icon-btn ${editing === i ? "on" : ""}" data-action="bd-edit" data-i="${i}" title="${L("Editar", "Edit")}" aria-label="${L("Editar", "Edit")}">${icons.pencil}</button>
        <button class="icon-btn" data-action="bd-del" data-i="${i}" title="${L("Remover", "Remove")}" aria-label="${L("Remover", "Remove")}">${icons.trash}</button>
      </div>`;
  }).join("");
}

function birthdayFormState() {
  const me = $("#bd-me").checked;
  $("#bd-name").disabled = me;
  $("#bd-rel").disabled = me;
  $("#bd-save").disabled = !me && !$("#bd-name").value.trim();
  $("#bd-save").textContent = editing == null ? L("Adicionar", "Add") : L("Salvar", "Save");
  $("#bd-cancel").hidden = editing == null;
  $("#bd-heading").textContent = editing == null ? L("Adicionar", "Add") : L("Editar aniversário", "Edit birthday");
}

function startEditing(i) {
  const b = data.birthdays[i];
  if (!b) return;
  editing = i;
  $("#bd-me").checked = isMe(b);
  $("#bd-name").value = isMe(b) ? "" : b.name;
  $("#bd-rel").value = b.relation || "";
  $("#bd-day").value = String(b.day);
  $("#bd-month").value = String(b.month);
  $("#bd-year").value = b.year ? String(b.year) : "";
  birthdayFormState();
  renderBirthdayList();
  $("#bd-name").focus();
}

function clearBirthdayForm() {
  editing = null;
  for (const id of ["#bd-name", "#bd-rel", "#bd-year"]) $(id).value = "";
  $("#bd-me").checked = false;
  $("#bd-day").value = "1";
  $("#bd-month").value = "1";
  birthdayFormState();
  renderBirthdayList();
}

const sortBirthdays = (list) => list.sort((a, b) => a.month - b.month || a.day - b.day);

async function saveBirthday() {
  const me = $("#bd-me").checked;
  const name = $("#bd-name").value.trim();
  if (!me && !name) return;
  const y = parseInt($("#bd-year").value.trim(), 10);
  const entry = {
    day: Number($("#bd-day").value), month: Number($("#bd-month").value),
    year: Number.isFinite(y) && y > 1900 && y <= new Date().getFullYear() ? y : null,
    name: me ? L("eu", "me") : name.replace(/,/g, " "), relation: me ? "" : $("#bd-rel").value.trim(),
  };
  const list = [...(data.birthdays || [])];
  if (editing != null) list.splice(editing, 1);
  list.push(entry);
  await persistBirthdays(sortBirthdays(list));
  clearBirthdayForm();
}

async function removeBirthday(i) {
  if (editing === i) clearBirthdayForm();
  else if (editing != null && editing > i) editing -= 1;
  const list = [...(data.birthdays || [])];
  list.splice(i, 1);
  await persistBirthdays(list);
}

async function persistBirthdays(list) {
  data.birthdays = list;
  renderBirthdayList();
  await call("save_birthdays", { list });
  if (editing == null) { await load(["birthdays"]); renderBirthdayList(); }
}

// ---------------------------------------------------------------- Conquistas

function renderAchievements() {
  const list = data.achievements || [];
  const n = list.filter((a) => a.unlockedAt != null).length;
  const date = (e) => new Date(e * 1000).toLocaleDateString(locale(), { day: "numeric", month: "numeric", year: "numeric" });
  content.innerHTML = `
    ${title(L("Conquistas", "Achievements"), L(`${n} de ${list.length} desbloqueadas. Quando você ganha uma, o Claudinho comemora.`,
      `${n} of ${list.length} unlocked. When you earn one, Claudinho celebrates.`))}
    <div class="grid3">
      ${list.map((a) => {
        const open = a.unlockedAt != null;
        return `
          <div class="card ach ${open ? "" : "locked"}">
            <span class="emoji">${open ? esc(a.emoji) : "🔒"}</span>
            <b>${esc(a.title)}</b>
            <span class="detail">${esc(a.detail)}</span>
            <small>${open ? L(`Desbloqueada em ${date(a.unlockedAt)}`, `Unlocked on ${date(a.unlockedAt)}`) : L("Bloqueada", "Locked")}</small>
          </div>`;
      }).join("")}
    </div>`;
}

// ---------------------------------------------------------------- Ajustes

const toggle = (key, name, detail) => `
  <div class="setting">
    <div><b>${name}</b><small>${detail}</small></div>
    <label class="switch"><input type="checkbox" role="switch" data-setting="${key}" aria-label="${esc(name)}"><span></span></label>
  </div>`;

function renderSettings() {
  const seg = (key, label, options) => `
    <div class="segmented" role="radiogroup" aria-label="${esc(label)}">
      ${options.map(([v, n]) => `<button role="radio" data-action="seg" data-key="${key}" data-value="${v}">${esc(n)}</button>`).join("")}
    </div>`;
  content.innerHTML = `
    ${title(L("Ajustes", "Settings"), L("Ligue e desligue o que o Claudinho faz.", "Turn on and off what Claudinho does."))}
    <div class="stack settings">
      <div class="card">
        <div class="setting">
          <div><b>Idioma / Language</b><small>${L("“Automático” segue o idioma do sistema.", "“Automatic” follows the system language.")}</small></div>
          ${seg("language", "Idioma / Language", [["auto", L("Automático", "Automatic")], ["pt", "Português"], ["en", "English"]])}
        </div>
      </div>
      <div class="card">
        <h3>${L("Bandeja", "Tray")}</h3>
        <div class="intro">${L("O Claudinho mora na bandeja do sistema: clique nele para abrir o painel (com Permitir e Negar) e use o botão direito para o menu.",
          "Claudinho lives in the system tray: click it to open the panel (with Allow and Deny) and right-click for the menu.")}</div>
        ${toggle("approve", L("Permitir e negar pelo Claudinho", "Allow and deny from Claudinho"),
          L("Quando o Claude pede permissão, aparecem os botões Permitir, Negar e Ver.", "When Claude asks for permission, the Allow, Deny and View buttons show up."))}
        <div class="setting">
          <div><b>${L("Tirinha flutuante", "Floating strip")}</b><small>${L("Uma tirinha por cima das janelas. Arraste para onde quiser.",
            "A small strip on top of your windows. Drag it wherever you like.")}</small></div>
          ${seg("floating", L("Tirinha flutuante", "Floating strip"), [["auto", L("Automático", "Automatic")], ["always", L("Sempre", "Always")], ["never", L("Nunca", "Never")]])}
        </div>
        ${toggle("minis", L("Um Claudinho por sessão", "One Claudinho per session"),
          L("Com 2 ou mais sessões abertas, cada uma ganha um bonequinho.", "With 2 or more sessions open, each one gets its own little buddy."))}
      </div>
      <div class="card">
        <h3>${L("Personalidade", "Personality")}</h3>
        ${toggle("autoDance", L("Dançar sozinho em datas especiais", "Dance on special days"),
          L("Feriados e aniversários, de vez em quando, com a mensagem do dia.", "Holidays and birthdays, every now and then, with the message of the day."))}
        ${toggle("breaks", L("Lembretes de café e almoço", "Coffee and lunch reminders"),
          L("Café às 10h e às 15h, almoço ao meio-dia.", "Coffee at 10 a.m. and 3 p.m., lunch at noon."))}
        ${toggle("sleep", L("Cochilar quando parado", "Nap when idle"),
          L("Depois de 10 minutos sem nada (ou de madrugada), ele dorme.", "After 10 minutes with nothing going on (or late at night), he falls asleep."))}
        ${toggle("battery", L("Reagir à bateria", "React to the battery"),
          L("Sua com bateria baixa e come um raio quando você liga o carregador.", "Sweats when the battery is low and eats a lightning bolt when you plug in the charger."))}
        ${toggle("errors", L("Facepalm quando um comando falha", "Facepalm when a command fails"),
          L("Uma reação rápida quando um teste ou build dá erro.", "A quick reaction when a test or build fails."))}
        ${toggle("surprises", L("Surpresas", "Surprises"),
          L("De vez em quando, quando está parado, ele apronta alguma coisa.", "Every now and then, when idle, he gets up to something."))}
        ${toggle("pet", L("Humor de bichinho", "Pet mood"),
          L("Seus prompts alimentam o Claudinho. Sem eles por um dia, ele fica com saudade.", "Your prompts feed Claudinho. A day without them and he starts missing you."))}
        ${toggle("music", L("Dançar no ritmo da música", "Dance to the music"),
          L("Balança com o que estiver tocando e mostra o nome da música. No Linux, precisa do playerctl.",
            "Sways to whatever is playing and shows the song name. On Linux, it needs playerctl."))}
      </div>
      <div class="card">
        <h3>${L("Clima", "Weather")}</h3>
        ${toggle("weather", L("Reagir ao clima", "React to the weather"),
          L("Guarda-chuva na chuva, óculos escuros no sol forte e cachecol no frio.", "Umbrella in the rain, sunglasses in strong sun and a scarf in the cold."))}
        <div class="setting">
          <div><b>${L("Cidade", "City")}</b><small>${L("Escreva “Cidade” ou “Cidade, Estado”. Usada só para buscar o clima no Open-Meteo.",
            "Type “City” or “City, State”. Only used to look up the weather on Open-Meteo.")}</small></div>
          <input type="text" class="city" id="city" placeholder="${L("Ex.: Campinas, São Paulo", "E.g.: Austin, Texas")}" autocomplete="off">
          <button class="btn" data-action="city-save">${L("Salvar", "Save")}</button>
        </div>
        <div class="weather-line" id="weather-line"></div>
      </div>
    </div>`;
  $("#city").value = data.settings?.city || "";
  syncSettings();
}

/** Põe os controles no estado salvo (sem mexer no que você está digitando). */
function syncSettings() {
  const s = data.settings || {};
  document.querySelectorAll("[data-setting]").forEach((i) => { i.checked = !!s[i.dataset.setting]; });
  document.querySelectorAll('[data-action="seg"]').forEach((b) => {
    const on = (s[b.dataset.key] || "auto") === b.dataset.value;
    b.classList.toggle("on", on);
    b.setAttribute("aria-checked", on);
  });
  const city = $("#city");
  if (city && document.activeElement !== city && !city.dataset.dirty) city.value = s.city || "";
  renderWeatherLine();
}

function renderWeatherLine() {
  const el = $("#weather-line");
  if (!el) return;
  const w = data.weather || { status: "off" };
  const s = data.settings || {};
  let cls = "", html;
  switch (w.status) {
    case "loading": html = `<span class="spinner"></span>${L("Buscando o clima…", "Checking the weather…")}`; break;
    case "ok": cls = "ok"; html = `📍 ${esc(w.place || s.city || "")}  ·  ${esc(w.summary)} ${L("agora", "now")}`; break;
    case "notFound": cls = "bad"; html = L("Não achei essa cidade. Tente só o nome, ou “Cidade, Estado”.", "Couldn't find that city. Try just the name, or “City, State”."); break;
    case "failed": cls = "bad"; html = L("Não consegui buscar o clima agora (sem internet?). Tento de novo em 30 minutos.",
      "Couldn't get the weather right now (no internet?). I'll try again in 30 minutes."); break;
    default: html = s.weather ? L("Nenhuma cidade ainda.", "No city yet.") : L("O clima está desligado.", "Weather is turned off.");
  }
  el.className = `weather-line ${cls}`;
  el.innerHTML = html;
}

async function setSetting(key, value) {
  data.settings = { ...data.settings, [key]: value };
  await call("set_setting", { key, value });
  if (key === "weather" || key === "city") { pollWeatherSoon(); }
  await load(["settings"]);
  if (await applyLanguage()) return;
  if (current.id === "ajustes") syncSettings();
}

// Depois de mudar o clima, olha de novo algumas vezes para mostrar "Buscando…" e o resultado.
function pollWeatherSoon() {
  let n = 0;
  const tick = async () => {
    await load(["weather"]);
    if (current.id === "ajustes") renderWeatherLine();
    n += 1;
    if (n < 3 || (n < 15 && data.weather?.status === "loading")) setTimeout(tick, 700);
  };
  tick();
}

function saveCity() {
  const el = $("#city");
  const c = el.value.trim();
  el.value = c;
  delete el.dataset.dirty;
  setSetting("city", c);
}

// ---------------------------------------------------------------- eventos

content.addEventListener("click", (e) => {
  const b = e.target.closest("[data-action]");
  if (!b) return;
  const a = b.dataset.action;
  if (a === "dance") call("dance");
  else if (a === "preview") preview(b.dataset.id, b);
  else if (a === "wear") wear(b.dataset.slot, b.dataset.id);
  else if (a === "bd-save") saveBirthday();
  else if (a === "bd-cancel") clearBirthdayForm();
  else if (a === "bd-edit") startEditing(Number(b.dataset.i));
  else if (a === "bd-del") removeBirthday(Number(b.dataset.i));
  else if (a === "seg") { setSetting(b.dataset.key, b.dataset.value); document.querySelectorAll(`[data-action="seg"][data-key="${b.dataset.key}"]`).forEach((x) => x.classList.toggle("on", x === b)); }
  else if (a === "city-save") saveCity();
});

content.addEventListener("change", (e) => {
  const t = e.target;
  if (t.dataset.setting) setSetting(t.dataset.setting, t.checked);
  if (t.id === "bd-me") birthdayFormState();
});
content.addEventListener("input", (e) => {
  if (e.target.id === "bd-name") birthdayFormState();
  if (e.target.id === "city") e.target.dataset.dirty = "1";
});
content.addEventListener("keydown", (e) => {
  if (e.key !== "Enter") return;
  if (e.target.id === "city") saveCity();
  else if (e.target.closest(".form") && e.target.tagName === "INPUT" && !$("#bd-save").disabled) saveBirthday();
});

function applyStatus(p) {
  if (!p) return;
  data.status = p;
  $("#side-status").textContent = statusTitle() || " ";
  const t = $("#now-title"), s = $("#now-sub");
  if (t) t.textContent = statusTitle();
  if (s) s.textContent = statusSubtitle();
}

/** Atualiza a seção aberta; só redesenha se algo mudou (e nunca por cima de um formulário). */
async function refresh() {
  if (document.visibilityState !== "visible") return;
  const id = current.id;
  const changed = await load([...new Set([...current.needs, "settings"])]);
  if (await applyLanguage()) return;
  if (!changed || id !== current.id) return;
  if (id === "ajustes") syncSettings();
  else if (id === "aniversarios") { if (editing == null) renderBirthdayList(); }
  else if (id !== "animacoes") current.render();
}

T.event.listen("status", (e) => applyStatus(e.payload));
T.event.listen("stats", () => refresh());
setInterval(refresh, 5000);
setInterval(() => { if (current.id === "ajustes" || current.id === "inicio") load(["weather"]).then((c) => { if (c && current.id === "ajustes") renderWeatherLine(); }); }, 2000);
setInterval(() => call("get_status").then(applyStatus), 15000);   // por garantia, caso um evento se perca
document.addEventListener("visibilitychange", () => { if (document.visibilityState === "visible") refresh(); });
window.addEventListener("hashchange", () => { const id = location.hash.slice(1); if (id && id !== current.id) go(id); });

// ---------------------------------------------------------------- começo

let start = location.hash.slice(1);
if (!sections.some((s) => s.id === start)) { try { start = localStorage.getItem("claudinho.section") || ""; } catch { start = ""; } }
call("get_status").then(applyStatus);
// Primeiro o idioma, depois a seção.
load(["settings"]).then(() => { langChanged = false; renderNav(); go(start || "inicio"); });
requestAnimationFrame(frame);
