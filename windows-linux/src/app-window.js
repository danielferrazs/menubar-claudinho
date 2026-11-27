// A janela do Claudinho (Início · Animações · Guarda-roupa · Aniversários · Conquistas · Ajustes).
// Porte de macos/Sources/AppWindow.swift; conversa com o núcleo só pelo que está em docs/CONTRATO.md.
import { drawCentered, danceDuration } from "./mascot.js";
import { groups, items as catalog, baseScene } from "./app-catalog.js";

const T = window.__TAURI__;
const call = (cmd, args) => Promise.resolve()
  .then(() => T.core.invoke(cmd, args))
  .catch((e) => { console.warn(`[claudinho] ${cmd} falhou:`, e); return null; });

const $ = (sel, root = document) => root.querySelector(sel);
const content = $("#content");
const scroller = $("#scroll");
const dark = matchMedia("(prefers-color-scheme: dark)");

// ---------------------------------------------------------------- dados

const data = {
  status: { status: { mood: "idle", title: "Pronto", subtitle: "Esperando seu prompt", sleeping: false, scene: {} }, mood_since: Date.now() / 1000, pinned: false },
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
  return changed;
}

// ---------------------------------------------------------------- utilidades

const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const num = (n) => Number(n || 0).toLocaleString("pt-BR");
const pad = (n) => String(n).padStart(2, "0");
const dayKey = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const parseDay = (s) => { const [y, m, d] = s.split("-").map(Number); return new Date(y, m - 1, d); };
const startOfDay = (d) => new Date(d.getFullYear(), d.getMonth(), d.getDate());
const daysBetween = (a, b) => Math.round((startOfDay(b) - startOfDay(a)) / 86400000);
const monthNames = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"];
const weekNames = ["seg", "ter", "qua", "qui", "sex", "sáb", "dom"];
const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);
const plural = (n, one, many) => (n === 1 ? one : many);

function hours(secs) {
  const m = Math.floor((secs || 0) / 60);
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
  const f = `${d.getDate()} de ${monthNames[d.getMonth()]}`;
  if (days === 0) return `Hoje, ${f}`;
  return days === 1 ? `Amanhã, ${f}` : `${f} · em ${days} dias`;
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
    if (!cv._warned) { console.warn("[claudinho] desenho falhou:", e); cv._warned = true; }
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

const sections = [
  { id: "inicio", name: "Início", icon: icons.home, needs: ["stats", "progress", "achievements", "holidays", "settings", "weather"], render: renderHome },
  { id: "animacoes", name: "Animações", icon: icons.sparkles, needs: [], render: renderAnimations },
  { id: "guarda-roupa", name: "Guarda-roupa", icon: icons.shirt, needs: ["wardrobe", "progress"], render: renderWardrobe },
  { id: "aniversarios", name: "Aniversários", icon: icons.gift, needs: ["birthdays"], render: renderBirthdays },
  { id: "conquistas", name: "Conquistas", icon: icons.trophy, needs: ["achievements"], render: renderAchievements },
  { id: "ajustes", name: "Ajustes", icon: icons.sliders, needs: ["settings", "weather"], render: renderSettings },
];
let current = sections[0];

$("#nav").innerHTML = sections.map((s) =>
  `<button class="nav-item" data-section="${s.id}">${s.icon}<span>${s.name}</span></button>`).join("");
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
  const p = data.progress || { xp: 0, level: 1, title: "Novato", progress: 0, nextLevelAt: 100, pet: { energy: 0, happiness: 0, label: "De boa" } };
  const pet = p.pet || { energy: 0, happiness: 0, label: "De boa" };
  const hol = data.holidays || {};
  const set = data.settings || {};
  const w = data.weather;
  const ach = data.achievements || [];
  const unlocked = ach.filter((a) => a.unlockedAt != null).length;
  const hr = new Date().getHours();
  const greeting = hr < 12 ? "Bom dia" : hr < 18 ? "Boa tarde" : "Boa noite";
  const today = cap(new Date().toLocaleDateString("pt-BR", { weekday: "long", day: "numeric", month: "long" }));
  const weekWork = weekDays(0).reduce((a, k) => a + (s.workByDay?.[k] || 0), 0);
  const days = s.days?.length || 0;
  const weatherLine = set.weather && w?.status === "ok"
    ? `<div class="weather">${esc(w.summary)} em ${esc((w.place || "").split(",")[0])}</div>` : "";

  const tile = (icon, value, label, detail) => `<div class="card tile">${icon}<div class="value">${esc(value)}</div><div class="label">${esc(label)}</div><div class="detail">${esc(detail)}</div></div>`;

  content.innerHTML = `
    <div class="home-head">
      ${title(`${greeting}!`, today)}
      <div class="level">
        <div class="name">Nível ${p.level} · ${esc(p.title)}</div>
        ${bar(p.progress)}
        <small>${num(p.xp)} XP · faltam ${num(Math.max(0, p.nextLevelAt - p.xp))} pro nível ${p.level + 1}</small>
      </div>
    </div>
    <div class="stack">
      ${hol.today ? `
        <div class="card today">
          <div><span class="eyebrow clay">Hoje</span><span class="title">${esc(hol.today.title)}</span><span class="sub">${esc(hol.today.subtitle)}</span></div>
          <button class="btn" data-action="dance">Dançar 🕺</button>
        </div>` : ""}
      <div class="card now">
        <canvas data-live></canvas>
        <div class="texts">
          <span class="eyebrow">Agora</span>
          <b id="now-title">${esc(statusTitle())}</b>
          <span class="sub" id="now-sub">${esc(statusSubtitle())}</span>
          ${weatherLine}
        </div>
        <div class="divider"></div>
        <div class="pet">
          <b>${esc(set.pet === false ? "De boa" : pet.label)}</b>
          <div class="line"><span>❤️</span>${bar(pet.happiness / 100)}</div>
          <div class="line"><span>⚡</span>${bar(pet.energy / 100, "gold")}</div>
        </div>
      </div>

      <div class="section-label">Números</div>
      <div class="grid4">
        ${tile(icons.flame, String(s.streak), plural(s.streak, "dia seguido", "dias seguidos"), `recorde: ${s.longestStreak} ${plural(s.longestStreak, "dia", "dias")}`)}
        ${tile(icons.bubble, num(s.prompts), "prompts", `${s.promptsToday} hoje`)}
        ${tile(icons.terminal, num(s.commands), "comandos rodados", `em ${days} ${plural(days, "dia", "dias")} de uso`)}
        ${tile(icons.clock, hours(s.workToday), "o Claude trabalhou hoje", `${hours(weekWork)} na semana`)}
      </div>

      <div class="section-label">Histórico</div>
      <div class="card">
        <div class="heat-head">
          <b>Seu uso nos últimos 12 meses</b>
          <small>menos</small>${[0, 1, 2, 3, 4].map((i) => `<i class="l${i}"></i>`).join("")}<small>mais</small>
        </div>
        ${heatmap(s.promptsByDay || {})}
      </div>
      ${weekCard(s)}

      <div class="section-label">Em breve</div>
      <div class="row soon">
        <div class="card">
          <span class="eyebrow">Próxima data especial</span>
          ${hol.next ? `<h3>${esc(hol.next.title)}</h3><span class="sub">${esc(when(hol.next.date))}</span>` : `<span class="sub">—</span>`}
        </div>
        <div class="card">
          <span class="eyebrow">Conquistas</span>
          <h3>${unlocked} de ${ach.length} desbloqueadas</h3>
          ${bar(unlocked / Math.max(1, ach.length))}
        </div>
      </div>
    </div>`;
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
    const label = `${d.getDate()} de ${monthNames[d.getMonth()].slice(0, 3)}: ${n} ${plural(n, "prompt", "prompts")}`;
    cells += d > today ? `<i class="future"></i>` : `<i class="l${level(n)}" title="${label}"></i>`;
  }
  return `<div class="heat">${cells}</div>`;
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
      const key = name.startsWith("scratch-") ? "Sem pasta" : name;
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
        <h3>Sua semana</h3>
        ${diff == null ? "" : `<span class="diff ${diff >= 0 ? "up" : ""}">${diff >= 0 ? `▲ ${diff}%` : `▼ ${-diff}%`} vs semana passada</span>`}
      </div>
      <div class="week-cols">
        <div>
          <span class="eyebrow">Por dia</span>
          <div class="days">
            ${counts.map((n, i) => `<div title="${n} ${plural(n, "prompt", "prompts")}"><i class="${n ? "on" : ""}" style="height:${Math.max(4, (64 * n) / maxC)}px"></i><span>${weekNames[i]}</span></div>`).join("")}
          </div>
        </div>
        <div>
          <span class="eyebrow">Destaques</span>
          <div class="facts">
            ${fact("Prompts", String(total))}${fact("Claude trabalhou", hours(work))}
            ${fact("Dia mais ativo", counts[best] > 0 ? weekNames[best] : "—")}${fact("Horário favorito", `${hour}h`)}
          </div>
        </div>
        <div>
          <span class="eyebrow">Projetos</span>
          ${top.length ? top.map(([n, c]) => `<div class="proj"><b title="${esc(n)}">${esc(n)}</b><span>${c} ${plural(c, "prompt", "prompts")}</span></div>`).join("") : `<span class="muted">—</span>`}
        </div>
      </div>
    </div>`;
}

// ---------------------------------------------------------------- Animações

const playing = new Map();   // id → timer do "Tocando no Claudinho…"

function renderAnimations() {
  galleryStart = performance.now();
  content.innerHTML = `
    ${title("Animações", "Tudo o que o Claudinho sabe fazer. Toque em “Ver no Claudinho” para ver lá.")}
    ${groups.map((g) => `
      <h2>${g}</h2>
      <div class="grid3" style="margin:10px 0 8px">
        ${catalog.filter((i) => i.group === g).map((i) => `
          <div class="card anim">
            <canvas data-anim="${i.id}"></canvas>
            <b>${esc(i.title)}</b>
            <div class="detail">${esc(i.detail)}</div>
            <button class="link" data-action="preview" data-id="${i.id}">${playing.has(i.id) ? "Tocando no Claudinho…" : "Ver no Claudinho"}</button>
          </div>`).join("")}
      </div>`).join("")}`;
}

function preview(id, button) {
  const item = catalogById[id];
  if (!item) return;
  const seconds = Math.max(4, Math.min(item.loop, 8));
  call("preview_scene", { scene: item.make(0), title: item.status.title, subtitle: item.status.subtitle, seconds });
  clearTimeout(playing.get(id));
  button.textContent = "Tocando no Claudinho…";
  playing.set(id, setTimeout(() => {
    playing.delete(id);
    const b = $(`[data-action="preview"][data-id="${id}"]`);
    if (b) b.textContent = "Ver no Claudinho";
  }, Math.max(6, seconds) * 1000));
}

// ---------------------------------------------------------------- Guarda-roupa

const slots = [["head", "Cabeça"], ["face", "Rosto"], ["neck", "Pescoço"]];

function renderWardrobe() {
  const list = data.wardrobe || [];
  const p = data.progress || { level: 1, title: "Novato" };
  const worn = slots.map(([s]) => list.find((a) => a.slot === s && a.worn)).filter(Boolean);
  content.innerHTML = `
    ${title("Guarda-roupa", "Vista o Claudinho. Peças novas aparecem com os níveis e as conquistas. Em datas especiais, a fantasia do dia vai por cima.")}
    <div class="stack">
      <div class="card wearing">
        <canvas data-live></canvas>
        <div>
          <span class="eyebrow">Vestindo agora</span>
          <b>${worn.length ? worn.map((a) => esc(a.name)).join(" · ") : "Nada, só o charme"}</b>
          <small>Nível ${p.level} · ${esc(p.title)}</small>
        </div>
      </div>
      ${slots.map(([slot, name]) => `
        <h2 style="margin-top:6px">${name}</h2>
        <div class="grid4">
          ${list.filter((a) => a.slot === slot).map((a) => `
            <button class="piece ${a.worn ? "on" : ""} ${a.unlocked ? "" : "locked"}" data-action="wear" data-slot="${slot}" data-id="${esc(a.id)}"
              ${a.unlocked ? "" : 'aria-disabled="true"'} aria-pressed="${a.worn}">
              <canvas data-thumb="${esc(a.id)}"></canvas>
              <b>${esc(a.name)}</b>
              <small>${a.unlocked ? (a.worn ? "Vestindo ✓" : "Toque para vestir") : `🔒 ${esc(a.unlockHint)}`}</small>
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

const isMe = (b) => (b.name || "").toLowerCase() === "eu";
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
    ${title("Aniversários", "No dia, o Claudinho põe chapéu de festa e dança pra lembrar você.")}
    <div class="stack">
      <div class="card form">
        <h3 id="bd-heading">Adicionar</h3>
        <div class="line">
          <input type="text" id="bd-name" placeholder="Nome" autocomplete="off">
          <input type="text" id="bd-rel" placeholder="Parentesco (opcional)" autocomplete="off">
        </div>
        <div class="line">
          <select id="bd-day" class="day" aria-label="Dia">${Array.from({ length: 31 }, (_, i) => `<option value="${i + 1}">${i + 1}</option>`).join("")}</select>
          <select id="bd-month" class="month" aria-label="Mês">${monthNames.map((m, i) => `<option value="${i + 1}">${m}</option>`).join("")}</select>
          <input type="text" id="bd-year" class="year" placeholder="Ano (opcional)" inputmode="numeric" maxlength="4" autocomplete="off">
          <label class="check"><input type="checkbox" id="bd-me"> É o meu</label>
          <span class="spacer"></span>
          <button class="btn plain" id="bd-cancel" data-action="bd-cancel" hidden>Cancelar</button>
          <button class="btn" id="bd-save" data-action="bd-save" disabled>Adicionar</button>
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
  if (!list.length) { el.innerHTML = `<div class="empty">Nenhum aniversário ainda.</div>`; return; }
  el.innerHTML = list.map(({ b, i, until }) => {
    const me = isMe(b);
    const line = [`${b.day} de ${monthNames[Math.max(0, Math.min(11, b.month - 1))]}`];
    if (b.relation) line.push(b.relation);
    if (b.year) {
      const age = new Date(Date.now() + until * 86400000).getFullYear() - b.year;
      if (age > 0) line.push(until === 0 ? `faz ${age} anos` : `vai fazer ${age}`);
    }
    const pill = until === 0 ? "Hoje! 🎉" : until === 1 ? "Amanhã" : `em ${until} dias`;
    return `
      <div class="card bday">
        <span class="emoji">${me ? "🥳" : "🎂"}</span>
        <div class="who"><b>${me ? "Você" : esc(b.name)}</b><small>${esc(line.join(" · "))}</small></div>
        <span class="pill ${until <= 7 ? "soon" : ""}">${pill}</span>
        <button class="icon-btn ${editing === i ? "on" : ""}" data-action="bd-edit" data-i="${i}" title="Editar" aria-label="Editar">${icons.pencil}</button>
        <button class="icon-btn" data-action="bd-del" data-i="${i}" title="Remover" aria-label="Remover">${icons.trash}</button>
      </div>`;
  }).join("");
}

function birthdayFormState() {
  const me = $("#bd-me").checked;
  $("#bd-name").disabled = me;
  $("#bd-rel").disabled = me;
  $("#bd-save").disabled = !me && !$("#bd-name").value.trim();
  $("#bd-save").textContent = editing == null ? "Adicionar" : "Salvar";
  $("#bd-cancel").hidden = editing == null;
  $("#bd-heading").textContent = editing == null ? "Adicionar" : "Editar aniversário";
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
    name: me ? "eu" : name.replace(/,/g, " "), relation: me ? "" : $("#bd-rel").value.trim(),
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
  const date = (e) => { const d = new Date(e * 1000); return `${d.getDate()}/${pad(d.getMonth() + 1)}/${d.getFullYear()}`; };
  content.innerHTML = `
    ${title("Conquistas", `${n} de ${list.length} desbloqueadas. Quando você ganha uma, o Claudinho comemora.`)}
    <div class="grid3">
      ${list.map((a) => {
        const open = a.unlockedAt != null;
        return `
          <div class="card ach ${open ? "" : "locked"}">
            <span class="emoji">${open ? esc(a.emoji) : "🔒"}</span>
            <b>${esc(a.title)}</b>
            <span class="detail">${esc(a.detail)}</span>
            <small>${open ? `Desbloqueada em ${date(a.unlockedAt)}` : "Bloqueada"}</small>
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
  content.innerHTML = `
    ${title("Ajustes", "Ligue e desligue o que o Claudinho faz.")}
    <div class="stack settings">
      <div class="card">
        <h3>Bandeja</h3>
        <div class="intro">O Claudinho mora na bandeja do sistema: clique nele para abrir o painel (com Permitir e Negar) e use o botão direito para o menu.</div>
        ${toggle("approve", "Permitir e negar pelo Claudinho", "Quando o Claude pede permissão, aparecem os botões Permitir, Negar e Ver.")}
        <div class="setting">
          <div><b>Tirinha flutuante</b><small>Uma tirinha por cima das janelas. Arraste para onde quiser.</small></div>
          <div class="segmented" role="radiogroup" aria-label="Tirinha flutuante">
            ${[["auto", "Automático"], ["always", "Sempre"], ["never", "Nunca"]].map(([v, n]) =>
              `<button role="radio" data-action="seg" data-key="floating" data-value="${v}">${n}</button>`).join("")}
          </div>
        </div>
        ${toggle("minis", "Um Claudinho por sessão", "Com 2 ou mais sessões abertas, cada uma ganha um bonequinho.")}
      </div>
      <div class="card">
        <h3>Personalidade</h3>
        ${toggle("autoDance", "Dançar sozinho em datas especiais", "Feriados e aniversários, de vez em quando, com a mensagem do dia.")}
        ${toggle("breaks", "Lembretes de café e almoço", "Café às 10h e às 15h, almoço ao meio-dia.")}
        ${toggle("sleep", "Cochilar quando parado", "Depois de 10 minutos sem nada (ou de madrugada), ele dorme.")}
        ${toggle("battery", "Reagir à bateria", "Sua com bateria baixa e come um raio quando você liga o carregador.")}
        ${toggle("errors", "Facepalm quando um comando falha", "Uma reação rápida quando um teste ou build dá erro.")}
        ${toggle("surprises", "Surpresas", "De vez em quando, quando está parado, ele apronta alguma coisa.")}
        ${toggle("pet", "Humor de bichinho", "Seus prompts alimentam o Claudinho. Sem eles por um dia, ele fica com saudade.")}
        ${toggle("music", "Dançar no ritmo da música", "Balança com o que estiver tocando e mostra o nome da música. No Linux, precisa do playerctl.")}
      </div>
      <div class="card">
        <h3>Clima</h3>
        ${toggle("weather", "Reagir ao clima", "Guarda-chuva na chuva, óculos escuros no sol forte e cachecol no frio.")}
        <div class="setting">
          <div><b>Cidade</b><small>Escreva “Cidade” ou “Cidade, Estado”. Usada só para buscar o clima no Open-Meteo.</small></div>
          <input type="text" class="city" id="city" placeholder="Ex.: Campinas, São Paulo" autocomplete="off">
          <button class="btn" data-action="city-save">Salvar</button>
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
    case "loading": html = `<span class="spinner"></span>Buscando o clima…`; break;
    case "ok": cls = "ok"; html = `📍 ${esc(w.place || s.city || "")}  ·  ${esc(w.summary)} agora`; break;
    case "notFound": cls = "bad"; html = "Não achei essa cidade. Tente só o nome, ou “Cidade, Estado”."; break;
    case "failed": cls = "bad"; html = "Não consegui buscar o clima agora (sem internet?). Tento de novo em 30 minutos."; break;
    default: html = s.weather ? "Nenhuma cidade ainda." : "O clima está desligado.";
  }
  el.className = `weather-line ${cls}`;
  el.innerHTML = html;
}

async function setSetting(key, value) {
  data.settings = { ...data.settings, [key]: value };
  await call("set_setting", { key, value });
  if (key === "weather" || key === "city") { pollWeatherSoon(); }
  await load(["settings"]);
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
  const changed = await load(current.needs);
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
go(start || "inicio");
requestAnimationFrame(frame);
