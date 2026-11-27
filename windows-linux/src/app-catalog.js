// Tudo o que o Claudinho sabe fazer, para a galeria "Animações" (porte de macos/Sources/Animations.swift).
import { danceDuration } from "./mascot.js";

export const groups = ["Estados", "Danças", "Momentos", "Fantasias"];

/** Uma cena completa (formato da seção 1 do contrato), com tudo desligado. */
export function baseScene(extra = {}) {
  return {
    mood: "idle", t: 0, sleeping: false, dance: null, danceStyle: 0, costume: null, accessories: [],
    special: null, specialT: 0, rain: false, music: false, sad: false, sweat: false, plain: false, alert: false,
    ...extra,
  };
}

// item = { id, group, title, detail, loop, make(t) → cena, status: { title, subtitle } }
export const items = [];
function add(id, group, title, detail, loop, status, make) {
  items.push({ id, group, title, detail, loop, status, make });
}

// Estados
add("idle", "Estados", "Pronto", "Olha pros lados, pula e dá uma voltinha", 16,
  { title: "Pronto", subtitle: "Esperando seu prompt" }, (t) => baseScene({ mood: "idle", t }));
add("working", "Estados", "Trabalhando", "Martela os tijolinhos enquanto o Claude trabalha", 6,
  { title: "Matutando...", subtitle: "$ npm test · 12s" }, (t) => baseScene({ mood: "working", t }));
add("waiting", "Estados", "Precisa de você", "Dá de ombros com um balão de pergunta", 6,
  { title: "Precisa de você", subtitle: "O Claude está pedindo permissão" }, (t) => baseScene({ mood: "waiting", t }));
add("done", "Estados", "Feito!", "Comemora com confete e balança a bandeira", 9,
  { title: "Feito!", subtitle: "Tudo pronto" }, (t) => baseScene({ mood: "done", t }));
add("sleep", "Estados", "Dormindo", "Cochila depois de 10 minutos parado", 8,
  { title: "Dormindo", subtitle: "zzz… manda um prompt pra me acordar" }, (t) => baseScene({ t, sleeping: true }));
add("sad", "Estados", "Com saudade", "Fica tristinho, com lágrima, depois de um dia sem prompts", 6,
  { title: "Com saudade", subtitle: "Tô com fome de prompt 🥺" }, (t) => baseScene({ t, sad: true }));
add("music", "Estados", "Curtindo música", "Balança no ritmo da música que está tocando", 4,
  { title: "Curtindo", subtitle: "♪ Música — Artista" }, (t) => baseScene({ t, music: true }));

// Danças
const dances = [
  ["Balanço", "Pulinhos de um lado pro outro"], ["Robô", "Poses travadas, mudando de um golpe"],
  ["Polichinelo", "Braços pra cima e pernas abrindo"], ["Moonwalk", "Desliza pra um lado olhando pro outro"],
  ["Disco", "Um braço pro alto e a mão na cintura"],
];
dances.forEach(([title, detail], i) => {
  add(`dance${i}`, "Danças", title, detail, danceDuration, { title: "Uhuul!", subtitle: title },
    (t) => baseScene({ dance: t, danceStyle: i }));
});

// Momentos
add("coffee", "Momentos", "Hora do café", "Às 10h e às 15h, com uma xícara fumegante", 5.2,
  { title: "Hora do café ☕", subtitle: "Bora uma pausa?" }, (t) => baseScene({ special: "coffee", specialT: t }));
add("lunch", "Momentos", "Hora do almoço", "Ao meio-dia, com uma tigela e uma colher", 4.4,
  { title: "Hora do almoço 🍽️", subtitle: "Saco vazio não para em pé" }, (t) => baseScene({ special: "lunch", specialT: t }));
add("charge", "Momentos", "Carregando", "Come um raio quando você liga o carregador", 3.6,
  { title: "Nham! ⚡", subtitle: "Carregando" }, (t) => baseScene({ special: "charge", specialT: t }));
add("facepalm", "Momentos", "Ops!", "Facepalm quando um comando falha", 3.2,
  { title: "Ops!", subtitle: "Falhou: Exit code 1" }, (t) => baseScene({ mood: "working", special: "facepalm", specialT: t, alert: true }));
add("rain", "Momentos", "Chuva", "Abre o guarda-chuva quando chove na sua cidade", 6,
  { title: "Pronto", subtitle: "Esperando seu prompt · 🌧️ 22°" }, (t) => baseScene({ t, rain: true }));
add("sweat", "Momentos", "Bateria baixa", "Sua frio abaixo de 15% de bateria", 6,
  { title: "Pronto", subtitle: "Bateria baixa…" }, (t) => baseScene({ t, sweat: true }));

// Fantasias
const costumes = [
  ["party", "Chapéu de festa", "Aniversários, Ano Novo e o aniversário do Claude"],
  ["santa", "Gorro de Natal", "Véspera e dia de Natal"],
  ["straw", "Chapéu de palha", "Santo Antônio, São João e São Pedro"],
  ["witch", "Chapéu de bruxa", "Halloween"],
  ["crown", "Coroa", "Dia de Reis"],
  ["mask", "Máscara", "Carnaval"],
  ["bunny", "Orelhinhas", "Páscoa"],
];
costumes.forEach(([costume, title, detail], i) => {
  add(`costume${i}`, "Fantasias", title, detail, 16, { title, subtitle: detail }, (t) => baseScene({ t, costume }));
});
