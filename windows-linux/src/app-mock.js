// Dados de mentira para abrir app.html num navegador comum, sem o núcleo em Rust.
// Só liga quando window.__TAURI__ não existe (no Tauri ele é injetado antes de qualquer script).
(function () {
  if (window.__TAURI__) return;
  const now = () => Date.now() / 1000;
  const pad = (n) => String(n).padStart(2, "0");
  const key = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;

  // Estatísticas: um ano de uso com fins de semana mais calmos.
  const promptsByDay = {}, workByDay = {}, promptsByDayProject = {};
  const projects = ["menubar-claudinho", "site-pessoal", "scratch-2026-11-27-12134e", "api-pagamentos"];
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 365; i++) {
    const d = new Date(); d.setDate(d.getDate() - i);
    if (rnd() < 0.3) continue;
    const weekend = d.getDay() === 0 || d.getDay() === 6;
    const n = Math.round(rnd() * (weekend ? 12 : 60));
    if (!n) continue;
    const k = key(d);
    promptsByDay[k] = n; workByDay[k] = n * 95;
    promptsByDayProject[k] = {};
    let left = n;
    for (const p of projects) { const m = Math.min(left, Math.round(rnd() * n)); if (m) promptsByDayProject[k][p] = m; left -= m; }
    if (left) promptsByDayProject[k][projects[0]] = (promptsByDayProject[k][projects[0]] || 0) + left;
  }
  const today = key(new Date());
  promptsByDay[today] = 23; workByDay[today] = 2 * 3600 + 14 * 60; promptsByDayProject[today] = { "menubar-claudinho": 15, "scratch-abc": 8 };
  const stats = {
    prompts: Object.values(promptsByDay).reduce((a, b) => a + b, 0), commands: 4821, failures: 57,
    days: Object.keys(promptsByDay), promptsByDay, workByDay, promptsByDayProject,
    promptsByHour: [0, 0, 0, 0, 0, 0, 1, 4, 12, 40, 55, 61, 20, 33, 58, 70, 64, 41, 22, 15, 9, 5, 2, 1],
    lastPrompt: now() - 600, streak: 6, longestStreak: 21, promptsToday: 23, workToday: workByDay[today],
  };

  const ach = [
    ["first", "👋", "Olá, Claude", "Mandou o primeiro prompt"], ["p100", "💬", "Papo bom", "100 prompts"],
    ["p1000", "🗣️", "Tagarela", "1.000 prompts"], ["c100", "⌨️", "Mão na massa", "100 comandos rodados"],
    ["c1000", "🚀", "Máquina de comandos", "1.000 comandos rodados"], ["f10", "🐛", "Errar é humano", "10 comandos que deram erro"],
    ["s3", "🔥", "Esquentando", "3 dias seguidos"], ["s7", "🔥", "Semana on fire", "7 dias seguidos"],
    ["s30", "🌋", "Vulcão", "30 dias seguidos"], ["d50", "📅", "Veterano", "50 dias usando o Claude"],
    ["early", "🌅", "Madrugador", "Um prompt entre 5h e 7h"], ["owl", "🦉", "Coruja", "Um prompt entre meia-noite e 4h"],
    ["weekend", "🏖️", "Nem no fim de semana", "Usou num sábado ou domingo"], ["multi", "🧠", "Multitarefa", "3 sessões trabalhando ao mesmo tempo"],
    ["dancer", "🕺", "Pé de valsa", "Viu as 5 danças"], ["bday", "🥳", "Codando no aniversário", "Usou o Claude no seu aniversário"],
    ["p500", "📣", "Conversador", "500 prompts"], ["p5000", "🏛️", "Lenda do papo", "5.000 prompts"],
    ["c5000", "🤖", "Terminal humano", "5.000 comandos rodados"], ["f100", "🪲", "Caçador de bugs", "100 comandos que deram erro (e seguiu em frente)"],
  ].map(([id, emoji, title, detail], i) => ({ id, emoji, title, detail, unlockedAt: i % 3 === 2 ? null : now() - i * 86400 * 9 }));

  const wardrobe = [
    ["cap", "Boné", "head", "Nível 2", true], ["beanie", "Gorro de lã", "head", "Conquista “Esquentando”", true],
    ["headphones", "Fone de ouvido", "head", "Nível 5", true], ["flower", "Florzinha", "head", "Nível 10", false],
    ["sunglasses", "Óculos escuros", "face", "Nível 3", true], ["nerdGlasses", "Óculos de nerd", "face", "Conquista “Mão na massa”", true],
    ["scarf", "Cachecol", "neck", "Nível 4", true], ["bowtie", "Gravata-borboleta", "neck", "Conquista “Papo bom”", false],
  ].map(([id, name, slot, unlockHint, unlocked]) => ({ id, name, slot, unlockHint, unlocked, worn: id === "cap" }));

  let birthdays = [
    { day: 15, month: 8, year: 1990, name: "Carlos", relation: "primo" },
    { day: 3, month: 12, year: null, name: "Ana", relation: "irmã" },
    { day: 28, month: 11, year: 1988, name: "eu", relation: "" },
  ];
  const settings = { autoDance: true, breaks: true, sleep: true, battery: true, errors: true, approve: true, surprises: true,
    pet: true, weather: true, minis: false, floating: "auto", city: "Campinas, São Paulo" };
  let weather = { status: "ok", place: "Campinas, São Paulo, Brasil", temperature: 24, kind: "mild", summary: "⛅ 24°" };

  const moods = [
    ["idle", "Pronto", "Esperando seu prompt"], ["working", "Matutando...", "$ npm test · 12s"],
    ["waiting", "Precisa de você", "O Claude está pedindo permissão"], ["done", "Feito!", "Tudo pronto"],
  ];
  let mi = 0, dance = null;
  const status = () => ({
    status: {
      mood: moods[mi][0], title: dance ? "Uhuul!" : moods[mi][1], subtitle: moods[mi][2],
      request: moods[mi][0] === "waiting" ? "$ npm test" : null, request_session: null, sleeping: false,
      scene: { dance, special: null, costume: null, accessories: wardrobe.filter((w) => w.worn).map((w) => w.id),
        rain: false, music: false, sad: false, sweat: false, alert: false },
    },
    mood_since: moodSince, pinned: false,
  });
  let moodSince = now();
  const listeners = {};
  const emit = (ev, payload) => (listeners[ev] || []).forEach((f) => f({ event: ev, payload }));
  setInterval(() => { mi = (mi + 1) % moods.length; moodSince = now(); emit("status", status()); }, 12000);

  const progress = () => ({ xp: 6240, level: 8, title: "Veterano", progress: (6240 - 4900) / (6400 - 4900), nextLevelAt: 6400,
    pet: { energy: 82, happiness: 91, label: "Feliz da vida 😄", sad: false } });
  const d = new Date(); d.setDate(d.getDate() + 12);

  const commands = {
    get_status: status,
    get_stats: () => stats,
    get_progress: progress,
    get_achievements: () => ach,
    get_birthdays: () => birthdays,
    save_birthdays: ({ list }) => { birthdays = list; },
    get_holidays: () => ({ today: { title: "Dia de Ação de Graças", subtitle: "Obrigado por codar comigo!", costume: null },
      next: { date: key(d), title: "Véspera de Natal", subtitle: "Ho ho ho" } }),
    get_settings: () => settings,
    set_setting: ({ key: k, value }) => {
      settings[k] = value;
      if (k === "city" || k === "weather") {
        weather = { ...weather, status: settings.weather ? "loading" : "off" };
        setTimeout(() => {
          if (!settings.weather) return;
          weather = /x/i.test(settings.city) ? { status: "notFound", place: "", temperature: null, kind: null, summary: "" }
            : { status: "ok", place: settings.city + ", Brasil", temperature: 19, kind: "rain", summary: "🌧️ 19°" };
        }, 1500);
      }
    },
    get_weather: () => weather,
    get_wardrobe: () => wardrobe,
    set_outfit: ({ slot, id }) => {
      wardrobe.forEach((w) => { if (w.slot === slot) w.worn = w.id === id; });
      emit("status", status());
    },
    dance: () => { dance = { style: Math.floor(Math.random() * 5), since: now() }; emit("status", status());
      setTimeout(() => { dance = null; emit("status", status()); }, 4200); },
    preview_scene: (args) => console.log("[mock] preview_scene", args),
    open_app_window: () => {},
  };

  window.__TAURI__ = {
    __mock: true,
    core: {
      invoke: (cmd, args) => new Promise((ok, fail) => {
        // Com ?real, usa o que `claudinho dump` imprimiu (arquivo dump.json ao lado), para testar com dados de verdade.
        const real = window.__CLAUDINHO_DUMP__;
        if (real && cmd in real) return setTimeout(() => ok(JSON.parse(JSON.stringify(real[cmd]))), 10);
        const f = commands[cmd];
        if (!f) return fail(`comando desconhecido: ${cmd}`);
        setTimeout(() => ok(JSON.parse(JSON.stringify(f(args || {}) ?? null))), 10);
      }),
    },
    event: {
      listen: (ev, f) => { (listeners[ev] = listeners[ev] || []).push(f); return Promise.resolve(() => {}); },
    },
  };
})();
