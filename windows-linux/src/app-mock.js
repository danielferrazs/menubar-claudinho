// Dados de mentira para abrir app.html num navegador comum, sem o núcleo em Rust.
// Só liga quando window.__TAURI__ não existe (no Tauri ele é injetado antes de qualquer script).
// Idioma: app.html?lang=en (ou ?lang=pt); sem isso, "auto" segue o idioma do navegador.
(function () {
  if (window.__TAURI__) return;
  const now = () => Date.now() / 1000;
  const urlLang = new URLSearchParams(location.search).get("lang");
  // O idioma em uso, como o núcleo resolve: "pt" | "en".
  const resolved = () => {
    const l = settings.language;
    if (l === "pt" || l === "en") return l;
    return (navigator.language || "en").toLowerCase().startsWith("pt") ? "pt" : "en";
  };
  const L = (pt, en) => (resolved() === "en" ? en : pt);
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

  // [id, emoji, [título, detalhe], [title, detail]]
  const achList = [
    ["first", "👋", ["Olá, Claude", "Mandou o primeiro prompt"], ["Hello, Claude", "Sent your first prompt"]],
    ["p100", "💬", ["Papo bom", "100 prompts"], ["Good chat", "100 prompts"]],
    ["p1000", "🗣️", ["Tagarela", "1.000 prompts"], ["Chatterbox", "1,000 prompts"]],
    ["c100", "⌨️", ["Mão na massa", "100 comandos rodados"], ["Hands-on", "100 commands run"]],
    ["c1000", "🚀", ["Máquina de comandos", "1.000 comandos rodados"], ["Command machine", "1,000 commands run"]],
    ["f10", "🐛", ["Errar é humano", "10 comandos que deram erro"], ["To err is human", "10 commands that failed"]],
    ["s3", "🔥", ["Esquentando", "3 dias seguidos"], ["Warming up", "3 days in a row"]],
    ["s7", "🔥", ["Semana on fire", "7 dias seguidos"], ["Week on fire", "7 days in a row"]],
    ["s30", "🌋", ["Vulcão", "30 dias seguidos"], ["Volcano", "30 days in a row"]],
    ["d50", "📅", ["Veterano", "50 dias usando o Claude"], ["Veteran", "50 days using Claude"]],
    ["early", "🌅", ["Madrugador", "Um prompt entre 5h e 7h"], ["Early bird", "A prompt between 5 and 7 a.m."]],
    ["owl", "🦉", ["Coruja", "Um prompt entre meia-noite e 4h"], ["Night owl", "A prompt between midnight and 4 a.m."]],
    ["weekend", "🏖️", ["Nem no fim de semana", "Usou num sábado ou domingo"], ["Not even on weekends", "Used it on a Saturday or Sunday"]],
    ["multi", "🧠", ["Multitarefa", "3 sessões trabalhando ao mesmo tempo"], ["Multitasker", "3 sessions working at once"]],
    ["dancer", "🕺", ["Pé de valsa", "Viu as 5 danças"], ["Twinkle toes", "Saw all 5 dances"]],
    ["bday", "🥳", ["Codando no aniversário", "Usou o Claude no seu aniversário"], ["Birthday coder", "Used Claude on your birthday"]],
    ["p500", "📣", ["Conversador", "500 prompts"], ["Conversationalist", "500 prompts"]],
    ["p5000", "🏛️", ["Lenda do papo", "5.000 prompts"], ["Chat legend", "5,000 prompts"]],
    ["c5000", "🤖", ["Terminal humano", "5.000 comandos rodados"], ["Human terminal", "5,000 commands run"]],
    ["f100", "🪲", ["Caçador de bugs", "100 comandos que deram erro (e seguiu em frente)"], ["Bug hunter", "100 failed commands (and you kept going)"]],
  ];
  const ach = () => achList.map(([id, emoji, pt, en], i) => ({
    id, emoji, title: L(pt[0], en[0]), detail: L(pt[1], en[1]), unlockedAt: i % 3 === 2 ? null : now() - i * 86400 * 9 }));

  const wardrobe = [
    ["cap", ["Boné", "Cap"], "head", ["Nível 2", "Level 2"], true],
    ["beanie", ["Gorro de lã", "Beanie"], "head", ["Conquista “Esquentando”", "Achievement “Warming up”"], true],
    ["headphones", ["Fone de ouvido", "Headphones"], "head", ["Nível 5", "Level 5"], true],
    ["flower", ["Florzinha", "Little flower"], "head", ["Nível 10", "Level 10"], false],
    ["sunglasses", ["Óculos escuros", "Sunglasses"], "face", ["Nível 3", "Level 3"], true],
    ["nerdGlasses", ["Óculos de nerd", "Nerd glasses"], "face", ["Conquista “Mão na massa”", "Achievement “Hands-on”"], true],
    ["scarf", ["Cachecol", "Scarf"], "neck", ["Nível 4", "Level 4"], true],
    ["bowtie", ["Gravata-borboleta", "Bow tie"], "neck", ["Conquista “Papo bom”", "Achievement “Good chat”"], false],
  ].map(([id, names, slot, hints, unlocked]) => ({ id, names, slot, hints, unlocked, worn: id === "cap" }));
  const wardrobeNow = () => wardrobe.map(({ names, hints, ...w }) => ({ ...w, name: L(...names), unlockHint: L(...hints) }));

  let birthdays = [
    { day: 15, month: 8, year: 1990, name: "Carlos", relation: "primo" },
    { day: 3, month: 12, year: null, name: "Ana", relation: "irmã" },
    { day: 28, month: 11, year: 1988, name: "eu", relation: "" },
  ];
  const settings = { autoDance: true, breaks: true, sleep: true, battery: true, errors: true, approve: true, surprises: true,
    pet: true, weather: true, minis: false, floating: "auto", city: "Campinas, São Paulo",
    language: urlLang === "en" || urlLang === "pt" ? urlLang : "auto" };
  let weather = { status: "ok", place: "Campinas, São Paulo, Brasil", temperature: 24, kind: "mild" };
  const weatherNow = () => ({ ...weather, summary: weather.temperature == null ? ""
    : weather.kind === "rain" ? `🌧️ ${weather.temperature}° · ${L("chovendo", "raining")}` : `⛅ ${weather.temperature}° · ${L("tempo ameno", "mild")}` });

  const moods = () => [
    ["idle", L("Pronto", "Ready"), L("Esperando seu prompt", "Waiting for your prompt")],
    ["working", L("Matutando...", "Pondering..."), "$ npm test · 12s"],
    ["waiting", L("Precisa de você", "Needs you"), L("O Claude está pedindo permissão", "Claude is asking for permission")],
    ["done", L("Feito!", "Done!"), L("Tudo pronto", "All done")],
  ][mi];
  let mi = 0, dance = null;
  const status = () => ({
    status: {
      mood: moods()[0], title: dance ? L("Uhuul!", "Woohoo!") : moods()[1], subtitle: moods()[2],
      request: moods()[0] === "waiting" ? "$ npm test" : null, request_session: null, sleeping: false,
      scene: { dance, special: null, costume: null, accessories: wardrobe.filter((w) => w.worn).map((w) => w.id),
        rain: false, music: false, sad: false, sweat: false, alert: false },
    },
    mood_since: moodSince, pinned: false,
  });
  let moodSince = now();
  const listeners = {};
  const emit = (ev, payload) => (listeners[ev] || []).forEach((f) => f({ event: ev, payload }));
  setInterval(() => { mi = (mi + 1) % 4; moodSince = now(); emit("status", status()); }, 12000);

  const progress = () => ({ xp: 6240, level: 8, title: L("Veterano", "Veteran"), progress: (6240 - 4900) / (6400 - 4900), nextLevelAt: 6400,
    pet: { energy: 82, happiness: 91, label: L("Feliz da vida 😄", "Happy as can be 😄"), sad: false } });
  const d = new Date(); d.setDate(d.getDate() + 12);

  const commands = {
    get_status: status,
    get_stats: () => stats,
    get_progress: progress,
    get_achievements: ach,
    get_birthdays: () => birthdays,
    save_birthdays: ({ list }) => { birthdays = list; },
    get_holidays: () => ({ today: { title: L("Ação de Graças 🦃", "Thanksgiving 🦃"), subtitle: L("Obrigado por codar comigo!", "Thanks for coding with me!"), costume: null },
      next: { date: key(d), title: L("Véspera de Natal 🎄", "Christmas Eve 🎄"), subtitle: L("Hoje tem ceia!", "Feast tonight!") } }),
    get_settings: () => ({ ...settings, lang: resolved() }),
    set_setting: ({ key: k, value }) => {
      settings[k] = value;
      if (k === "language") setTimeout(() => { emit("status", status()); emit("stats", null); }, 20);
      if (k === "city" || k === "weather") {
        weather = { ...weather, status: settings.weather ? "loading" : "off" };
        setTimeout(() => {
          if (!settings.weather) return;
          weather = /x/i.test(settings.city) ? { status: "notFound", place: "", temperature: null, kind: null }
            : { status: "ok", place: settings.city + ", Brasil", temperature: 19, kind: "rain" };
        }, 1500);
      }
    },
    get_weather: weatherNow,
    get_wardrobe: wardrobeNow,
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
        if (!f) return fail(`unknown command: ${cmd}`);
        setTimeout(() => ok(JSON.parse(JSON.stringify(f(args || {}) ?? null))), 10);
      }),
    },
    event: {
      listen: (ev, f) => { (listeners[ev] = listeners[ev] || []).push(f); return Promise.resolve(() => {}); },
    },
  };
})();
