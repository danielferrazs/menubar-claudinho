// Liga as telas (painel e tirinha) ao núcleo em Rust: recebe o status e desenha o Claudinho.
import { drawCentered } from "./mascot.js";
import { L, setLang } from "./i18n.js";

const T = window.__TAURI__;
const invoke = T.core.invoke;
const win = T.window.getCurrentWindow();

let state = { status: { mood: "idle", title: "", subtitle: "", request: null, sleeping: false }, mood_since: Date.now() / 1000, pinned: false };

const $ = (id) => document.getElementById(id);
const dark = () => matchMedia("(prefers-color-scheme: dark)").matches;
const strip = document.body.dataset.view === "strip";

/** Os textos fixos do painel e da tirinha, no idioma atual. */
function applyTexts() {
  document.title = strip ? L("Claudinho (tirinha)", "Claudinho (strip)") : "Claudinho";
  const set = (id, prop, v) => { const el = $(id); if (el) el[prop] = v; };
  const what = document.querySelector(".ask .what");
  if (what) what.textContent = L("O Claude quer permissão para:", "Claude wants permission to:");
  if (strip) {
    set("allow", "title", L("Permitir", "Allow"));
    set("deny", "title", L("Negar", "Deny"));
  } else {
    set("allow", "textContent", L("✓ Permitir", "✓ Allow"));
    set("deny", "textContent", L("✕ Negar", "✕ Deny"));
  }
  set("look", "textContent", L("Ver", "View"));
  set("pin", "title", L("Fixar: fica sempre aberto e dá para arrastar", "Pin: stays open and can be dragged around"));
  fit();
}

/** Pega o idioma do núcleo ("pt" | "en", com o "auto" já resolvido). */
async function syncLang() {
  const s = await invoke("get_settings").catch(() => null);
  if (s && (setLang(s.lang) || !syncLang.done)) { syncLang.done = true; applyTexts(); }
}

function render() {
  const s = state.status;
  $("title").textContent = s.title;
  $("sub").textContent = s.subtitle;
  const ask = $("ask");
  if (ask) {
    ask.classList.toggle("hidden", !s.request);
    if (s.request) $("what").textContent = s.request;
  }
  const pin = $("pin");
  if (pin) { pin.classList.toggle("on", state.pinned); pin.textContent = state.pinned ? "📌" : "📍"; }
  document.body.toggleAttribute("data-tauri-drag-region", state.pinned || document.body.dataset.always === "drag");
  fit();
}

// O painel cresce/encolhe com o conteúdo (Permitir / Negar aparecem e somem).
let lastH = 0;
function fit() {
  const card = document.querySelector(".card");
  const h = Math.ceil(card.getBoundingClientRect().height);
  if (h && h !== lastH) { lastH = h; win.setSize(new T.dpi.LogicalSize(Math.ceil(card.getBoundingClientRect().width), h)); }
}

// O Claudinho animado: até 30 quadros por segundo, e só quando a janela está na tela.
const canvas = $("mascot");
const ctx = canvas.getContext("2d");
let visible = true, lastDraw = 0;
setInterval(async () => { visible = await win.isVisible(); }, 500);
function frame(now) {
  requestAnimationFrame(frame);
  if (!visible || now - lastDraw < 33) return;
  lastDraw = now;
  const dpr = window.devicePixelRatio || 1;
  const w = canvas.clientWidth, h = canvas.clientHeight;
  if (canvas.width !== w * dpr) { canvas.width = w * dpr; canvas.height = h * dpr; }
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  ctx.clearRect(0, 0, w, h);
  drawCentered(ctx, 0, 0, w, h, sceneFrom(state), { stayPut: true, light: !dark() });
}

/** Monta a cena do desenho a partir do status (docs/CONTRATO.md, seções 1 e 2). */
function sceneFrom(p) {
  const s = p.status, sc = s.scene || {}, now = Date.now() / 1000;
  return {
    mood: s.mood, t: now - p.mood_since, sleeping: s.sleeping,
    dance: sc.dance ? now - sc.dance.since : null, danceStyle: sc.dance ? sc.dance.style : 0,
    special: sc.special ? sc.special.kind : null, specialT: sc.special ? now - sc.special.since : 0,
    costume: sc.costume || null, accessories: sc.accessories || [],
    rain: !!sc.rain, music: !!sc.music, sad: !!sc.sad, sweat: !!sc.sweat,
  };
}

// Cliques no Claudinho: 2 (duplo clique) abre a sessão do Claude; 5 rápidos, ele dança.
// Espera um instante depois do último clique para saber quantos foram.
let taps = 0, tapTimer = null;
canvas.addEventListener("click", () => {
  taps += 1;
  clearTimeout(tapTimer);
  if (taps >= 5) { taps = 0; invoke("dance"); return; }
  tapTimer = setTimeout(() => {
    if (taps === 2) invoke("open_session");
    taps = 0;
  }, 350);
});

for (const [id, value] of [["allow", "allow"], ["deny", "deny"], ["look", "dialog"]]) {
  $(id)?.addEventListener("click", () => {
    invoke("answer", { value });
    if (!state.pinned && value !== "dialog" && document.body.dataset.view === "panel") invoke("hide_panel");
  });
}
$("pin")?.addEventListener("click", () => invoke("set_pinned", { pinned: !state.pinned }));

T.event.listen("status", (e) => { state = e.payload; render(); });
T.event.listen("stats", () => syncLang());   // os ajustes (e o idioma) mudam com este aviso
syncLang();
invoke("get_status").then((p) => { state = p; render(); });
requestAnimationFrame(frame);
