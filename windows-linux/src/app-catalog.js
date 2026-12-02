// Tudo o que o Claudinho sabe fazer, para a galeria "Animações" (porte de macos/Sources/Animations.swift).
// Os textos vêm em pares [português, English] e saem no idioma atual (L de i18n.js).
import { danceDuration } from "./mascot.js";
import { L } from "./i18n.js";

const tr = (pair) => L(pair[0], pair[1]);

const groupNames = {
  states: ["Estados", "States"],
  dances: ["Danças", "Dances"],
  moments: ["Momentos", "Moments"],
  costumes: ["Fantasias", "Costumes"],
};
export const groups = Object.keys(groupNames);
export const groupName = (g) => tr(groupNames[g]);

/** Uma cena completa (formato da seção 1 do contrato), com tudo desligado. */
export function baseScene(extra = {}) {
  return {
    mood: "idle", t: 0, sleeping: false, dance: null, danceStyle: 0, costume: null, accessories: [],
    special: null, specialT: 0, rain: false, music: false, sad: false, sweat: false, plain: false, alert: false,
    ...extra,
  };
}

// item = { id, group, title, detail, loop, make(t) → cena, status: { title, subtitle } }
// title, detail e status são lidos na hora, já no idioma atual.
export const items = [];
function add(id, group, title, detail, loop, status, make) {
  items.push({
    id, group, loop, make,
    get title() { return tr(title); },
    get detail() { return tr(detail); },
    get status() { return { title: tr(status.title), subtitle: tr(status.subtitle) }; },
  });
}
const same = (s) => [s, s];

// Estados
add("idle", "states", ["Pronto", "Ready"], ["Olha pros lados, pula e dá uma voltinha", "Looks around, hops and takes a little spin"], 16,
  { title: ["Pronto", "Ready"], subtitle: ["Esperando seu prompt", "Waiting for your prompt"] }, (t) => baseScene({ mood: "idle", t }));
add("working", "states", ["Trabalhando", "Working"], ["Martela os tijolinhos enquanto o Claude trabalha", "Hammers the little bricks while Claude works"], 6,
  { title: ["Matutando...", "Pondering..."], subtitle: same("$ npm test · 12s") }, (t) => baseScene({ mood: "working", t }));
add("waiting", "states", ["Precisa de você", "Needs you"], ["Dá de ombros com um balão de pergunta", "Shrugs with a question bubble"], 6,
  { title: ["Precisa de você", "Needs you"], subtitle: ["O Claude está pedindo permissão", "Claude is asking for permission"] },
  (t) => baseScene({ mood: "waiting", t }));
add("done", "states", ["Feito!", "Done!"], ["Comemora com confete e balança a bandeira", "Celebrates with confetti and waves the flag"], 9,
  { title: ["Feito!", "Done!"], subtitle: ["Tudo pronto", "All done"] }, (t) => baseScene({ mood: "done", t }));
add("sleep", "states", ["Dormindo", "Sleeping"], ["Cochila depois de 10 minutos parado", "Dozes off after 10 idle minutes"], 8,
  { title: ["Dormindo", "Sleeping"], subtitle: ["zzz… manda um prompt pra me acordar", "zzz… send a prompt to wake me up"] },
  (t) => baseScene({ t, sleeping: true }));
add("sad", "states", ["Com saudade", "Missing you"], ["Fica tristinho, com lágrima, depois de um dia sem prompts", "Gets a little sad, with a tear, after a day without prompts"], 6,
  { title: ["Com saudade", "Missing you"], subtitle: ["Tô com fome de prompt 🥺", "I'm hungry for prompts 🥺"] }, (t) => baseScene({ t, sad: true }));
add("music", "states", ["Curtindo música", "Vibing to music"], ["Balança no ritmo da música que está tocando", "Sways to the beat of whatever is playing"], 4,
  { title: ["Curtindo", "Vibing"], subtitle: ["♪ Música — Artista", "♪ Song — Artist"] }, (t) => baseScene({ t, music: true }));

// Danças
const dances = [
  [["Balanço", "Sway"], ["Pulinhos de um lado pro outro", "Little hops from side to side"]],
  [["Robô", "Robot"], ["Poses travadas, mudando de um golpe", "Stiff poses that snap from one to the next"]],
  [["Polichinelo", "Jumping jacks"], ["Braços pra cima e pernas abrindo", "Arms up and legs apart"]],
  [["Moonwalk", "Moonwalk"], ["Desliza pra um lado olhando pro outro", "Glides one way while looking the other"]],
  [["Disco", "Disco"], ["Um braço pro alto e a mão na cintura", "One arm up high and a hand on the hip"]],
];
dances.forEach(([title, detail], i) => {
  add(`dance${i}`, "dances", title, detail, danceDuration, { title: ["Uhuul!", "Woohoo!"], subtitle: title },
    (t) => baseScene({ dance: t, danceStyle: i }));
});

// Momentos
add("coffee", "moments", ["Hora do café", "Coffee time"], ["Às 10h e às 15h, com uma xícara fumegante", "At 10 a.m. and 3 p.m., with a steaming cup"], 5.2,
  { title: ["Hora do café ☕", "Coffee time ☕"], subtitle: ["Bora uma pausa?", "Time for a break?"] }, (t) => baseScene({ special: "coffee", specialT: t }));
add("lunch", "moments", ["Hora do almoço", "Lunch time"], ["Ao meio-dia, com uma tigela e uma colher", "At noon, with a bowl and a spoon"], 4.4,
  { title: ["Hora do almoço 🍽️", "Lunch time 🍽️"], subtitle: ["Saco vazio não para em pé", "Can't code on an empty stomach"] },
  (t) => baseScene({ special: "lunch", specialT: t }));
add("charge", "moments", ["Carregando", "Charging"], ["Come um raio quando você liga o carregador", "Eats a lightning bolt when you plug in the charger"], 3.6,
  { title: ["Nham! ⚡", "Yum! ⚡"], subtitle: ["Carregando", "Charging"] }, (t) => baseScene({ special: "charge", specialT: t }));
add("facepalm", "moments", ["Ops!", "Oops!"], ["Facepalm quando um comando falha", "Facepalm when a command fails"], 3.2,
  { title: ["Ops!", "Oops!"], subtitle: ["Falhou: Exit code 1", "Failed: Exit code 1"] },
  (t) => baseScene({ mood: "working", special: "facepalm", specialT: t, alert: true }));
add("rain", "moments", ["Chuva", "Rain"], ["Abre o guarda-chuva quando chove na sua cidade", "Opens the umbrella when it rains in your city"], 6,
  { title: ["Pronto", "Ready"], subtitle: ["Esperando seu prompt · 🌧️ 22°", "Waiting for your prompt · 🌧️ 22°"] }, (t) => baseScene({ t, rain: true }));
add("sweat", "moments", ["Bateria baixa", "Low battery"], ["Sua frio abaixo de 15% de bateria", "Breaks a sweat below 15% battery"], 6,
  { title: ["Pronto", "Ready"], subtitle: ["Bateria baixa…", "Low battery…"] }, (t) => baseScene({ t, sweat: true }));

// Fantasias
const costumes = [
  ["party", ["Chapéu de festa", "Party hat"], ["Aniversários, Ano Novo e o aniversário do Claude", "Birthdays, New Year and Claude's birthday"]],
  ["santa", ["Gorro de Natal", "Santa hat"], ["Véspera e dia de Natal", "Christmas Eve and Christmas Day"]],
  ["straw", ["Chapéu de palha", "Straw hat"], ["Santo Antônio, São João e São Pedro", "Brazil's June festivals"]],
  ["witch", ["Chapéu de bruxa", "Witch hat"], ["Halloween", "Halloween"]],
  ["crown", ["Coroa", "Crown"], ["Dia de Reis", "Three Kings' Day"]],
  ["mask", ["Máscara", "Mask"], ["Carnaval", "Carnival"]],
  ["bunny", ["Orelhinhas", "Bunny ears"], ["Páscoa", "Easter"]],
];
costumes.forEach(([costume, title, detail], i) => {
  add(`costume${i}`, "costumes", title, detail, 16, { title, subtitle: detail }, (t) => baseScene({ t, costume }));
});
