// O Claudinho em canvas — portado de Sources/Mascot.swift (versão Mac).
// Tudo é feito de retângulos, numa grade onde o corpo vai de x 11 a 96 e os pés tocam o chão em y 86.
// O canvas usa y para baixo, igual à versão Mac.

const G = {
  body: { x: 11, y: 0, w: 85, h: 60 },
  lArm: { x: 0, y: 22, w: 22, h: 22 },
  rArm: { x: 85, y: 22, w: 22, h: 22 },
  lPivot: [11, 33], rPivot: [96, 33],
  eyeX: [20, 76], eyeY: 12, eyeSize: 11,
  legX: [11, 32, 64, 85], legW: 11, hip: 60, ground: 86,
  bodyPivot: [53.5, 60],
  viewTop: -21, viewUnits: 110,
};
G.bodyMidX = G.body.x + G.body.w / 2;

const C = {
  clay: "#D97757", eye: "#2A1B16", wood: "#8A5A3B", steel: "#A7AFB8", steelDark: "#7D858F",
  brick: "#C9B8A6", brickNew: "#F0DCC4", gold: "#F2C14E", flagDark: "#4A4A4A",
};
let onLight = false;                                    // fundo claro: os detalhes brancos ficam cinza
const paper = () => (onLight ? "#9A9286" : "#F4F1EA");
const pole = () => (onLight ? "#9A9286" : "#D9D4CB");
const whitePole = () => (onLight ? "#9A9286" : "#FFFFFF");
const confettiAll = () => ["#D97757", "#F2C14E", "#6FB7E8", "#8BD17C", "#E86FA8", onLight ? "#9A9286" : "#F4F1EA"];

// Cores das cenas extras (fantasias, acessórios, specials).
const C2 = {
  get white() { return onLight ? "#A39C90" : "#F4F1EA"; },
  red: "#D64541", gold: "#F2C14E", blue: "#6FB7E8", pink: "#E86FA8", straw: "#E8C77A", strawDark: "#C9A04E",
  purple: "#7D4CA8", night: "#3B2A4A", orange: "#F28C38", coffee: "#6B4226", green: "#8BD17C", drop: "#7FC8F8",
};

// Fatia de cada acessório (só os da cabeça somem com fantasia).
const accessorySlot = { cap: "head", beanie: "head", headphones: "head", flower: "head",
  sunglasses: "face", nerdGlasses: "face", scarf: "neck", bowtie: "neck" };

// --- matemática (estilo GSAP) ---
const clamp01 = (x) => Math.min(1, Math.max(0, x));
const seg = (t, a, b) => clamp01((t - a) / (b - a));
const power2Out = (x) => 1 - (1 - x) * (1 - x);
const power2InOut = (x) => (x < 0.5 ? 2 * x * x : 1 - Math.pow(-2 * x + 2, 2) / 2);
const power3In = (x) => x * x * x;
const lerp = (a, b, k) => a + (b - a) * k;
const rad = (d) => (d * Math.PI) / 180;
const fmod = (a, b) => { const r = a % b; return r < 0 ? r + b : r; };
const sineOut = (x) => Math.sin((x * Math.PI) / 2);
const power1InOut = (x) => power2InOut(x) * 0.5 + x * 0.5;

class LCG {
  constructor(seed) { this.s = (BigInt(seed) * 2654435761n + 1013904223n) | 1n; }
  next() {
    this.s = (this.s * 6364136223846793005n + 1442695040888963407n) & 0xFFFFFFFFFFFFFFFFn;
    return Number((this.s >> 33n) & 0xFFFFFFn) / 0xFFFFFF;
  }
}

function pose() {
  return {
    gx: 0, gy: 0, bodyDX: 0, bodyDY: 0, bodyRot: 0, bodySY: 1,
    eyeDX: 0, eyeDY: 0, blink: 1, eyes: "normal",
    lArm: { dx: 0, dy: 0, rot: 0 }, rArm: { dx: 0, dy: 0, rot: 0 },
    legRot: [0, 0, 0, 0], legSY: [1, 1, 1, 1], legLift: [0, 0, 0, 0],
    rArmHidden: false, rArmReach: 0, legUpperDX: 0, legHipPivot: false,
  };
}

function breathe(p, t) {
  const b = Math.sin((t * 2 * Math.PI) / 2.8);
  p.bodySY = 1 + 0.02 * b; p.lArm.dy -= 0.7 * b; p.rArm.dy -= 0.7 * b;
}
function blink(p, t) {
  const bt = fmod(t, 3.7);
  if (bt > 3.56 || (Math.floor(t / 3.7) % 3 === 2 && bt > 3.3 && bt < 3.42)) p.blink = 0.15;
}
function lean(p, k) {
  const a = Math.abs(k), s = k < 0 ? -1 : 1;
  p.eyeDX += 3 * s * a; p.bodyRot += 3 * s * a; p.bodyDX += 3 * s * a; p.bodyDY -= 5 * a;
  const rot = k < 0 ? [-7, -8, -8, -9] : [9, 8, 8, 7];
  const sy = k < 0 ? [0.35, 0.3, 0.2, 0.15] : [0.15, 0.2, 0.3, 0.35];
  for (let i = 0; i < 4; i++) { p.legRot[i] += rot[i] * a; p.legSY[i] += sy[i] * a; }
}

// --- Pronto: olha pros lados, pula e dá uma voltinha ---
const walkDistance = 70, lookDuration = 3.4, walkDuration = 1.5, restDuration = 0.6, restAfterWalk = 1.8;
const idleHalf = restDuration + lookDuration + walkDuration + restAfterWalk, idleLoop = idleHalf * 2;

function idlePose(t) {
  const p = pose();
  const lt = fmod(t, idleLoop), goingBack = lt >= idleHalf;
  const u = goingBack ? lt - idleHalf : lt, dir = goingBack ? -1 : 1, startX = goingBack ? walkDistance : 0;
  p.gx = startX;
  if (u < restDuration) { breathe(p, u); blink(p, t); return p; }
  const v = u - restDuration;
  if (v < lookDuration) {
    let k;
    if (v < 1.0) k = -power2Out(seg(v, 0, 0.35));
    else if (v < 2.0) k = lerp(-1, 1, power2InOut(seg(v, 1.0, 1.35)));
    else k = 1 - power2Out(seg(v, 2.0, 2.3));
    lean(p, k);
    if (v < 2.3) blink(p, t);
    if (v >= 2.3) p.eyeDY = 4 * power2Out(seg(v, 2.3, 2.45));
    if (v >= 2.55 && v < 2.65) {
      const c = power3In(seg(v, 2.55, 2.65));
      p.bodyDY = 8 * c; p.lArm.dy = 4 * c; p.rArm.dy = 4 * c;
    } else if (v >= 2.65 && v < 3.15) {
      const h = v < 2.9 ? sineOut(seg(v, 2.65, 2.9)) : 1 - power3In(seg(v, 2.9, 3.15));
      p.gy = -14 * h; p.gx += dir * 6 * seg(v, 2.65, 3.15);
    } else if (v >= 3.15) {
      const c = power2Out(seg(v, 3.15, 3.4));
      p.gx += dir * 6; p.bodyDY = 9 * c; p.lArm.dy = -2 * c; p.rArm.dy = -2 * c;
      p.legHipPivot = true; p.eyeDY = 4 * (1 - c); p.eyeDX = 4 * dir * c;
    }
    return p;
  }
  const w = v - lookDuration;
  if (w < walkDuration) {
    const prog = power1InOut(seg(w, 0, walkDuration - 0.2));
    p.gx += dir * (6 + (walkDistance - 6) * prog);
    p.legHipPivot = true;
    const phase = (w / 0.26) * 2 * Math.PI, standUp = seg(w, walkDuration - 0.2, walkDuration);
    const low = 9 * (1 - power2Out(standUp));
    p.bodyDY = low + 1.5 * Math.abs(Math.sin(phase)) * (1 - standUp);
    p.eyeDX = 4 * dir;
    for (let i = 0; i < 4; i++) {
      const s = Math.sin(phase + (i % 2 === 0 ? 0 : Math.PI)) * (1 - standUp);
      p.legLift[i] = low + (s > 0.15 ? 7 : 0);
    }
    p.lArm.dy = -2 * (1 - standUp); p.rArm.dy = p.lArm.dy;
  } else {
    p.gx = startX + dir * walkDistance; breathe(p, w - walkDuration); blink(p, t);
  }
  return p;
}

// --- Trabalhando: martelo ---
const hammerPeriod = 0.72, hammerImpact = 0.58;
function hammerAngle(u) {
  if (u < 0.34) return lerp(95, -35, power2Out(u / 0.34));
  if (u < 0.48) return -35 - 5 * Math.sin((Math.PI * (u - 0.34)) / 0.14);
  if (u < hammerImpact) return lerp(-35, 95, power3In((u - 0.48) / 0.1));
  return 95 - 10 * Math.sin((Math.PI * (u - hammerImpact)) / (hammerPeriod - hammerImpact));
}
function workingPose(t) {
  const p = pose(), u = fmod(t, hammerPeriod), ang = hammerAngle(u);
  p.rArm.rot = ang; p.bodyRot = ((ang - 30) / 65) * 2.5; p.bodyDX = ((ang - 30) / 65) * 1.5;
  if (u >= hammerImpact) {
    const k = 1 - (u - hammerImpact) / (hammerPeriod - hammerImpact);
    p.bodySY = 1 - 0.05 * k; p.lArm.dy = 2 * k;
  }
  p.eyeDX = 3; p.rArmReach = 11;
  for (let i = 0; i < 4; i++) p.legRot[i] = p.bodyRot * 0.8;
  return p;
}

// --- Precisa de você: dá de ombros ---
function waitingPose(t) {
  const p = pose(); breathe(p, t); blink(p, t); p.eyeDY = -2;
  const u = fmod(t, 1.6); let lift = 0;
  if (u < 0.14) lift = power2Out(u / 0.14);
  else if (u < 0.55) lift = 1;
  else if (u < 0.68) lift = lerp(1, -0.45, power3In(seg(u, 0.55, 0.68)));
  else if (u < 0.84) lift = lerp(-0.45, 0.15, power2Out(seg(u, 0.68, 0.84)));
  else if (u < 0.96) lift = lerp(0.15, 0, power2InOut(seg(u, 0.84, 0.96)));
  p.lArm.dx = -11; p.rArm.dx = 11;
  p.lArm.dy += 9 - 8 * lift; p.rArm.dy += 9 - 8 * lift;
  p.bodyDY -= 3 * Math.max(0, lift); p.eyeDY -= Math.max(0, lift);
  return p;
}

// --- Dormindo ---
function sleepPose(t) {
  const p = pose(), b = Math.sin((t * 2 * Math.PI) / 4.2);
  p.blink = 0.12; p.eyeDY = 3; p.bodyDY = 3 + 1.5 * b; p.bodySY = 1 + 0.025 * b;
  p.lArm.dy = 4; p.rArm.dy = 4;
  return p;
}

// --- Danças (5 toques rápidos; tocar de novo dançando passa pra próxima) ---
// Toda dança termina igual: um pulo com os dois braços pra cima.
// Os braços são blocos 22x22, então em vez de girar eles são colocados nestes pontos
// ([x pra fora do corpo, y pra baixo]).
const danceDuration = 4.2, danceStyles = 5;
const armRest = [0, 0], armOut = [11, 0], armUp = [11, -27], armHigh = [16, -34], armDown = [8, 12], armHip = [7, 8];
const mix = (a, b, k) => [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k];
function place(p, l, r) { p.lArm.dx = -l[0]; p.lArm.dy = l[1]; p.rArm.dx = r[0]; p.rArm.dy = r[1]; }

function dancePose(style, t) {
  if (t > danceDuration - 0.7) {
    const p = pose(); p.eyes = "happy";
    const u = seg(t, danceDuration - 0.7, danceDuration - 0.35);
    p.gy = -12 * Math.sin(u * Math.PI); place(p, armHigh, armHigh); p.bodySY = 1.04; return p;
  }
  switch (fmod(Math.trunc(style) || 0, danceStyles)) {
    case 1: return robotPose(t);
    case 2: return jumpingJackPose(t);
    case 3: return moonwalkPose(t);
    case 4: return discoPose(t);
    default: return groovePose(t);
  }
}

// Balanço: de um lado pro outro com um pulinho a cada batida, um braço em cima e outro pra fora, trocando.
function groovePose(t) {
  const p = pose(); p.eyes = "happy";
  const beat = 0.32, swing = Math.sin((t * Math.PI) / beat);
  lean(p, swing * 0.7); p.gx = 9 * swing; p.gy = -7 * Math.abs(swing);
  const k = (swing + 1) / 2;
  place(p, mix(armOut, armUp, k), mix(armUp, armOut, k));
  if (Math.trunc(t / (beat * 4)) % 2 === 1) p.bodyRot += 6 * swing;   // rebolado extra a cada dois compassos
  return p;
}

// Robô: duro, estalando de uma pose pra outra a cada batida.
function robotPose(t) {
  const p = pose(); p.eyes = "focused";
  const beat = 0.28, step = Math.trunc(t / beat) % 4, snap = seg(fmod(t, beat), 0, 0.05);
  const poses = [[armUp, armOut, -3], [armUp, armUp, 0], [armOut, armUp, 3], [armDown, armDown, 0]];
  const prev = poses[(step + 3) % 4], cur = poses[step];
  place(p, mix(prev[0], cur[0], snap), mix(prev[1], cur[1], snap));
  p.bodyDX = prev[2] + (cur[2] - prev[2]) * snap;
  p.eyeDX = cur[2] * 1.3;
  p.gy = step === 3 ? -3 : 0;
  p.legLift = step % 2 === 0 ? [4, 0, 4, 0] : [0, 4, 0, 4];
  return p;
}

// Polichinelo: pula com os braços voando pra cima e as pernas abrindo, cai amassadinho.
function jumpingJackPose(t) {
  const p = pose(); p.eyes = "happy";
  const u = fmod(t, 0.5) / 0.5, open = Math.sin(u * Math.PI);
  p.gy = -12 * open;
  place(p, mix(armDown, armHigh, open), mix(armDown, armHigh, open));
  p.legRot = [-14, -5, 5, 14].map((r) => r * open);
  if (u < 0.12) p.bodySY = 0.92;
  return p;
}

// Moonwalk: desliza pra um lado olhando pro outro, as pernas se revezando, e volta.
function moonwalkPose(t) {
  const p = pose();
  const phase = fmod(t, 3.0) / 3.0, goingLeft = phase < 0.5;
  const k = goingLeft ? phase * 2 : (phase - 0.5) * 2;
  p.gx = goingLeft ? 35 - 70 * k : -35 + 70 * k;
  const face = goingLeft ? 1 : -1;                     // olha pro lado contrário de onde vai
  p.eyeDX = 4 * face; p.bodyRot = -4 * face;
  const beat = Math.trunc(t / 0.22) % 2;
  p.legLift = beat === 0 ? [7, 0, 7, 0] : [0, 7, 0, 7];
  const sw = (Math.sin((t * 2 * Math.PI) / 0.44) + 1) / 2;
  place(p, mix(armRest, armOut, sw), mix(armOut, armRest, sw));
  return p;
}

// Disco: um braço aponta lá pro alto e depois pra baixo cruzando, a outra mão na cintura.
function discoPose(t) {
  const p = pose(); p.eyes = "happy";
  const k = Math.sin((t * 2 * Math.PI) / 0.8), up = (k + 1) / 2;
  place(p, armHip, mix(armDown, armHigh, up));
  p.bodyRot = 5 * k; p.bodyDX = 3 * k; p.gy = -3 * Math.abs(k); p.eyeDX = 3 * k;
  return p;
}

// --- Cenas extras: café, almoço, carregando, facepalm, saudade, música ---
// Café: xícara na mão direita, levantada pra um gole de vez em quando.
const sipOf = (t) => { const u = fmod(t, 2.6); return u > 1.4 && u < 2.2 ? Math.sin(seg(u, 1.4, 2.2) * Math.PI) : 0; };
function coffeePose(t) {
  const p = pose(), sip = sipOf(t);
  p.rArm.dx = 6; p.rArm.dy = 6 - 16 * sip;
  p.eyes = sip > 0.5 ? "happy" : "normal";
  p.eyeDX = 2; p.bodyRot = -2 * sip;
  breathe(p, t);
  return p;
}

// Almoço: tigela na frente, a mão da colher subindo e descendo.
function lunchPose(t) {
  const p = pose(); p.eyes = "happy";
  const bite = Math.max(0, Math.sin((t * 2 * Math.PI) / 1.1));
  p.lArm.dx = 10; p.lArm.dy = 16;
  p.rArm.dx = -8; p.rArm.dy = 16 - 14 * bite;
  p.eyeDY = 2; p.gy = -1.5 * bite;
  return p;
}

// Carregando: pega um raio e leva um choque de energia.
function chargePose(t) {
  const p = pose(), k = fmod(t, 1.2);
  const jolt = k > 0.55 && k < 0.85 ? Math.sin(seg(k, 0.55, 0.85) * Math.PI) : 0;
  p.eyes = jolt > 0 ? "happy" : "normal";
  p.eyeDX = jolt > 0 ? 0 : 4;
  p.gy = -9 * jolt;
  p.lArm.dx = -11 * jolt; p.lArm.dy = -20 * jolt;
  p.rArm.dx = 11 * jolt; p.rArm.dy = -20 * jolt;
  p.bodySY = 1 + 0.05 * jolt;
  return p;
}

// Facepalm: a mão direita sobe até o olho, o corpo murcha.
function facepalmPose(t) {
  const p = pose(), up = power2Out(seg(t, 0, 0.25));
  p.rArmHidden = up > 0.5;                             // a mão no rosto é desenhada por cima (drawPalm)
  p.rArm.dx = -12 * up; p.rArm.dy = -15 * up;
  p.bodyRot = -4 * up; p.bodyDY = 3 * up; p.eyeDY = 3 * up;
  p.blink = 1 - 0.6 * up;
  p.lArm.dy = 4 * up;
  const shake = t > 0.4 ? Math.sin(((t - 0.4) * 2 * Math.PI) / 0.5) : 0;   // balança a cabeça devagar
  p.bodyDX = 2 * shake;
  return p;
}

// Saudade: olhos pra baixo, ombros caídos, suspiros lentos.
function sadPose(t) {
  const p = pose(), b = Math.sin((t * 2 * Math.PI) / 3.6);
  p.eyeDY = 4; p.eyeDX = -1; p.bodyDY = 3 + b;
  p.lArm.dy = 6; p.rArm.dy = 6; p.bodyRot = -2;
  blink(p, t);
  return p;
}

// Música: um quique a cada batida, balançando de um lado pro outro.
function musicPose(t) {
  const p = pose(); p.eyes = "happy";
  const beat = 0.5, k = Math.sin((t * Math.PI) / beat), a = Math.abs(k);
  p.bodyDY = 3 * a; p.bodyRot = 3 * k; p.eyeDX = 2 * k;
  p.lArm.dy = 3 * a; p.rArm.dy = 3 * a;
  p.legSY = [1, 1, 1, 1].map((v) => v - 0.04 * a);
  return p;
}

// --- Feito: pisões e bandeira ---
const celebrateDuration = 3.0, stompFrame = 0.125, flagFrame = 0.08;
const flagRise = [["limp", 0, 0, 0], ["half", 0, 0, 0], ["edge", -2, -1, 0]];
const flagLoop = [["right", -5, -3, 4], ["right", -5, -4, 4], ["edge", 0, 0, 0], ["edge", 0, 0, 0], ["left", 4, 3, 0],
  ["left", 4, 4, 0], ["leftHigh", 4, 5, 0], ["leftHigh", 0, 5, 0], ["edge", 0, 0, 0]];
function flagKey(tf) {
  const step = Math.floor(tf / flagFrame);
  const k = step < flagRise.length ? flagRise[step] : flagLoop[(step - flagRise.length) % flagLoop.length];
  return { shape: k[0], sway: k[1], hand: k[2], lhand: k[3] };
}
function flagPose(tf) {
  const p = pose(), k = flagKey(tf);
  p.eyes = "happy"; p.rArmHidden = true; p.bodyDX = k.sway; p.legUpperDX = k.sway;
  p.lArm.dx = -11; p.lArm.dy = 10 + k.lhand;
  return p;
}
function flagCells(shape) {
  const cells = [];
  const column = (c, top, bottom, ragged = false) => {
    for (let r = top; r <= bottom; r++) if (!(ragged && (r - top) % 2 === 1)) cells.push([c, r]);
  };
  switch (shape) {
    case "limp": column(1, 0, 4); column(2, 1, 5, true); break;
    case "half": for (let c = 1; c <= 5; c++) column(c, Math.floor(c / 2), Math.floor(c / 2) + 3, c === 5); break;
    case "edge": column(-1, 0, 3); for (let c = 1; c <= 4; c++) column(c, Math.floor(c / 3), 5 - Math.floor(c / 2), c === 4); break;
    case "right": for (let c = 1; c <= 7; c++) { const top = Math.max(0, Math.floor((c - 2) / 2)); column(c, top, top + 3, c === 7); } break;
    case "left": for (let c = 1; c <= 6; c++) column(-c, c <= 4 ? 0 : c - 4, c <= 3 ? 3 : c, c === 6); break;
    case "leftHigh": for (let c = 1; c <= 7; c++) column(-c, c >= 4 ? -1 : 0, c <= 3 ? 4 : 3, c === 7); break;
  }
  return cells;
}

// Até onde a vista sobe: abre espaço pros pulos, chapéus, zzz, guarda-chuva e a bandeira.
function viewTop(sc) {
  if (sc.dance != null) return -40;
  if (sc.special === "coffee" || sc.special === "lunch" || sc.special === "charge") return -34;
  if (sc.costume && sc.mood !== "done") return -38;      // espaço pro chapéu
  if (sc.sleeping) return -30;
  if (sc.rain || sc.music) return -40;                    // guarda-chuva / notinhas
  if (sc.accessories.some((a) => accessorySlot[a] === "head")) return -30;
  if (sc.mood !== "done") return G.viewTop;
  if (sc.t <= celebrateDuration) return -80;
  return lerp(-80, -38, power2InOut(seg(sc.t - celebrateDuration, 0, 0.35)));
}

// ---------------------------------------------------------------- desenho
function fill(c, color, x, y, w, h) { c.fillStyle = color; c.fillRect(x, y, w, h); }
// Igual ao px() da versão Mac, com transparência opcional.
function px(c, x, y, w, h, color, alpha = 1) {
  if (alpha !== 1) { c.globalAlpha = Math.max(0, Math.min(1, alpha)); c.fillStyle = color; c.fillRect(x, y, w, h); c.globalAlpha = 1; }
  else { c.fillStyle = color; c.fillRect(x, y, w, h); }
}

// O que vale pra cena toda enquanto desenha (como os static da versão Mac).
let costume = null, accessories = [], umbrella = false;

function applyArm(c, a, pivot) {
  c.translate(a.dx, a.dy); c.translate(pivot[0], pivot[1]); c.rotate(rad(a.rot)); c.translate(-pivot[0], -pivot[1]);
}
function applyBody(c, p) {
  c.translate(p.bodyDX, p.bodyDY); c.translate(G.bodyPivot[0], G.bodyPivot[1]);
  c.rotate(rad(p.bodyRot)); c.scale(1, p.bodySY); c.translate(-G.bodyPivot[0], -G.bodyPivot[1]);
}

function drawMascot(c, p, prop, bodyProp) {
  c.save(); c.translate(p.gx, p.gy);
  // Pernas: giram nos pés e são cortadas no chão.
  c.save(); c.beginPath(); c.rect(-60, -80, 300, 80 + G.ground); c.clip();
  c.fillStyle = C.clay;
  for (let i = 0; i < 4; i++) {
    c.save();
    if (p.legHipPivot) {
      c.translate(G.legX[i] + G.legW / 2, G.hip + p.bodyDY); c.rotate(rad(p.legRot[i]));
      const len = G.ground - G.hip - p.legLift[i];
      c.fillRect(-G.legW / 2, -6, G.legW, len + 6); c.restore(); continue;
    }
    c.translate(G.legX[i] + G.legW / 2, G.ground); c.rotate(rad(p.legRot[i])); c.scale(1, p.legSY[i]);
    const full = G.ground - G.hip + 6;
    if (p.legUpperDX !== 0) {
      const foot = 9;
      c.fillRect(-G.legW / 2, -foot, G.legW, foot);
      c.fillRect(-G.legW / 2 + p.legUpperDX, -full, G.legW, full - foot + 0.5);
    } else c.fillRect(-G.legW / 2, -full, G.legW, full - p.legLift[i]);
    c.restore();
  }
  c.restore();
  // Corpo e braços.
  c.save(); applyBody(c, p); c.fillStyle = C.clay;
  const arms = [[p.lArm, G.lArm, G.lPivot]];
  if (!p.rArmHidden) arms.push([p.rArm, { ...G.rArm, w: G.rArm.w + p.rArmReach }, G.rPivot]);
  for (const [arm, r, pivot] of arms) { c.save(); applyArm(c, arm, pivot); c.fillRect(r.x, r.y, r.w, r.h); c.restore(); }
  c.fillRect(G.body.x, G.body.y, G.body.w, G.body.h);
  drawEyes(c, p);
  for (const a of accessories) if (!(accessorySlot[a] === "head" && costume)) drawAccessory(c, a, p);
  if (costume) drawCostume(c, costume, p);
  if (umbrella) drawUmbrella(c);
  if (bodyProp) bodyProp(c);
  if (prop) { c.save(); applyArm(c, p.rArm, G.rPivot); prop(c); c.restore(); }
  c.restore(); c.restore();
}

function drawEyes(c, p) {
  c.fillStyle = C.eye;
  for (const ex of G.eyeX) {
    const x = ex + p.eyeDX, y = G.eyeY + p.eyeDY;
    if (p.eyes === "normal") { const h = G.eyeSize * p.blink; c.fillRect(x, y + (G.eyeSize - h) / 2, G.eyeSize, h); }
    else if (p.eyes === "focused") c.fillRect(x, y + 3, G.eyeSize, 6);
    else {
      const cx = (ex < G.bodyMidX ? G.bodyMidX - 24 : G.bodyMidX + 24) + p.eyeDX, hy = G.body.y + 8.5 + p.eyeDY;
      c.fillRect(cx - 6, hy, 12, 6); c.fillRect(cx - 12, hy + 6, 6, 6); c.fillRect(cx + 6, hy + 6, 6, 6);
    }
  }
}

function drawHammer(c) {
  fill(c, C.wood, 110, 4, 5, 30); fill(c, C.steel, 101, -4, 23, 11); fill(c, C.steelDark, 119, -4, 5, 11);
  fill(c, C.clay, G.rArm.x, G.rArm.y, G.rArm.w + 11, G.rArm.h);
}

function drawFlag(c, tf) {
  const k = flagKey(tf), g = 6.5, handTop = G.rArm.y, hx = G.rArm.x + k.hand;
  fill(c, C.clay, hx, handTop, G.rArm.w, G.rArm.h);
  const poleX = hx + 15, topShift = k.shape === "leftHigh" ? g : 0, poleTopY = handTop - 7 * g;
  for (const [col, row] of flagCells(k.shape))
    fill(c, (row + col) % 2 === 0 ? paper() : C.flagDark, poleX + topShift + col * g, poleTopY + row * g, g, g);
  c.fillStyle = whitePole();
  for (let y = poleTopY; y < handTop; y += g) c.fillRect(y >= handTop - 3 * g ? poleX : poleX + topShift, y, g, g + 0.3);
}

function drawWall(c, t) {
  const strikes = t < hammerImpact ? 0 : Math.floor((t - hammerImpact) / hammerPeriod) + 1;
  const n = Math.floor(strikes / 2) % 17;
  for (let i = 0; i < n; i++) {
    const row = Math.floor(i / 4), col = i % 4;
    let y = G.ground - (row + 1) * 8 + 1;
    const x = 135 + col * 13 + (row % 2 === 1 ? 6 : 0);
    let color = C.brick;
    if (i === n - 1) {
      const landed = hammerImpact + (2 * n - 1) * hammerPeriod, k = clamp01((t - landed) / 0.16);
      y -= 14 * (1 - k) * (1 - k);
      if (t - landed < 0.5) color = C.brickNew;
    }
    fill(c, color, x, y, 12, 7);
  }
}

function drawSparks(c, t) {
  if (t < hammerImpact) return;
  const k = Math.floor((t - hammerImpact) / hammerPeriod), age = t - (hammerImpact + k * hammerPeriod);
  if (age >= 0.26) return;
  const rng = new LCG(k);
  for (let i = 0; i < 6; i++) {
    const ang = -Math.PI * (0.15 + 0.7 * rng.next()), v = 90 + 80 * rng.next();
    const x = 133 + Math.cos(ang) * v * age, y = 52 + Math.sin(ang) * v * age + 260 * age * age;
    const sz = age < 0.15 ? 4 : 3;
    fill(c, i % 2 === 0 ? C.gold : paper(), Math.round(x / 2) * 2, Math.round(y / 2) * 2, sz, sz);
  }
}

function drawStompSprite(c, frame) {
  const P = G.legW, mirrored = frame >= 5, f = frame >= 4 ? frame - 4 : frame;
  const px = (x) => (mirrored ? 8 - x : x);
  let rects = [];
  const cell = (x0, y0, x1, y1) => {
    const a = px(x0), b = px(x1);
    rects.push([G.body.x + Math.min(a, b) * P, G.ground - y1 * P, Math.abs(b - a) * P, (y1 - y0) * P]);
  };
  let eyes = [];
  if (f === 0) {
    for (const lx of [0, 2, 5, 7]) cell(lx, 0, lx + 1, 1.5);
    cell(0, 1, 8, 6.75); cell(-2, 1.75, 0, 3.75); cell(8, 1.75, 10, 3.75);
    eyes = [[0.9, 3.75], [5.9, 3.75]];
  } else {
    const reachHigh = f === 2, lift = f === 3 || f === 2 ? 0.3 : 0, drop = reachHigh ? -0.25 : 0;
    cell(0, 0, 1, 2.6); cell(2, 0, 3, 2.6); cell(5, lift, 6, 3.1); cell(7, lift, 8, 3.1);
    cell(0, 2.33 + drop, 2, 8.5 + drop); cell(2, 2.33 + drop, 4, 9.0 + drop); cell(4, 2.8 + drop, 8, 9.5 + drop);
    if (reachHigh) { cell(7.5, 8.2, 8, 9.6); cell(7.9, 8.25, 9.5, 10.45); cell(8, 7.9, 9.0, 8.3); cell(8, 7.6, 8.5, 7.95); }
    else cell(7.75, 7.5, 9.75, 10.4);
    if (reachHigh) cell(-2, 2.9, 0, 4.9); else cell(-2, 4.25, 0, 6.3);
    eyes = [[0.9, 6.45 + drop], [6.0, 7.5 + drop]];
  }
  c.fillStyle = C.clay; for (const r of rects) c.fillRect(...r);
  rects = []; for (const [ex, ey] of eyes) cell(ex, ey, ex + 1, ey + 1);
  c.fillStyle = C.eye; for (const r of rects) c.fillRect(...r);
}

const burstY = [-65, -72, -76, -70, -58, -42, -22, 0];
const burstFrames = [
  [[43, 39, 0], [55, 39, 0], [103, 44, 1], [91, 56, 1], [18, 72, 2], [18, 84, 2], [56, 72, 1], [56, 84, 1], [103, 86, 0], [91, 98, 0], [30, 109, 2], [42, 121, 2], [113, 119, 2], [101, 131, 2]],
  [[67, 20, 0], [79, 20, 0], [135, 20, 1], [147, 20, 1], [67, 46, 1], [79, 58, 1], [19, 51, 2], [31, 63, 2], [114, 85, 0], [126, 85, 0], [54, 109, 2], [66, 109, 2], [149, 121, 2], [161, 133, 2]],
  [[81, 21, 0], [69, 33, 0], [149, 32, 1], [161, 44, 1], [69, 65, 1], [81, 65, 1], [12, 78, 2], [24, 78, 2], [116, 86, 0], [128, 98, 0], [55, 109, 2], [43, 121, 2], [163, 127, 2], [163, 139, 2]],
  [[73, 26, 0], [73, 38, 0], [204, 34, 1], [204, 46, 1], [67, 66, 1], [55, 78, 1], [17, 92, 2], [140, 92, 0], [152, 92, 0], [37, 119, 2], [37, 131, 2], [198, 136, 2], [186, 148, 2]],
  [[70, 56, 0], [82, 68, 0], [204, 88, 1], [70, 109, 1], [17, 120, 2], [157, 127, 0], [32, 154, 2], [198, 172, 2], [186, 184, 2]],
  [[59, 99, 0], [189, 127, 1], [17, 193, 2], [177, 222, 2]],
  [[17, 149, 0], [147, 176, 1]],
  [[17, 203, 1]],
];
const confettiColors = ["#D97757", "#C46686", "#6A9BCC"];
function drawConfetti(c, t) {
  const cycle = 8 * stompFrame, k = 0.42, cellW = 235 * k, sq = 12 * k;
  for (const [delay, mirrored] of [[stompFrame, false], [6 * stompFrame, true]]) {
    if (t < delay) continue;
    const start = delay + Math.floor((t - delay) / cycle) * cycle;
    if (start >= celebrateDuration) continue;
    const frame = Math.floor((t - start) / stompFrame);
    if (frame >= 8) continue;
    const cellX = mirrored ? G.bodyMidX + 15 - cellW : G.bodyMidX - 15, cellY = -40 + burstY[frame] * 0.6;
    for (const [x, y, col] of burstFrames[frame]) {
      const lx = mirrored ? cellW - x * k - sq : x * k;
      fill(c, confettiColors[col], cellX + lx, cellY + y * k, sq, sq);
    }
  }
}

const questionGlyph = [".###.", "#...#", "....#", "..##.", "..#..", ".....", "..#.."];
function drawBubble(c, t) {
  const u = fmod(t, 1.6); let hop = 0, tilt = 0;
  if (u < 0.16) hop = Math.sin(((u / 0.16) * Math.PI) / 2);
  else if (u < 0.55) { hop = 1; tilt = 12 * Math.sin(((u - 0.16) / 0.39) * 2 * Math.PI); }
  else if (u < 0.7) hop = 1 - power3In(seg(u, 0.55, 0.7)) * 1.25;
  else if (u < 0.86) hop = lerp(-0.25, 0, power2Out(seg(u, 0.7, 0.86)));
  const px = 4, w = px * 5, h = px * 7;
  c.save(); c.translate(114 + w / 2, -12 - hop * 5 + h); c.rotate(rad(tilt)); c.translate(-w / 2, -h);
  c.fillStyle = C.clay;
  questionGlyph.forEach((row, r) => [...row].forEach((ch, col) => { if (ch === "#") c.fillRect(col * px, r * px, px, px); }));
  c.restore();
}

function drawZzz(c, t) {
  for (let i = 0; i < 3; i++) {
    const k = fmod(t / 2.4 + i / 3, 1), s = 4 + 3 * k, x = 100 + 22 * k, y = 4 - 38 * k;
    c.globalAlpha = k < 0.15 ? k / 0.15 : k > 0.75 ? (1 - k) / 0.25 : 1;
    c.fillStyle = C2.white;
    c.fillRect(x, y, s * 3, s); c.fillRect(x + s * 2, y + s, s, s); c.fillRect(x + s, y + s * 2, s, s); c.fillRect(x, y + s * 3, s * 3, s);
  }
  c.globalAlpha = 1;
}

// --- Cenas extras: adereços ---
// A mão do facepalm, sobre o olho direito, um tom mais escuro pra aparecer contra o rosto.
function drawPalm(c, t) {
  const up = power2Out(seg(t, 0, 0.25));
  if (up <= 0.5) return;
  px(c, 70, 5 + 10 * (1 - up), 24, 22, "#C0613F");
  px(c, 92, 14, 10, 14, "#C0613F");                    // pulso até a beira do corpo
}

// Bateria fraca: uma gotinha de suor escorrendo.
function drawSweat(c, t) {
  const k = fmod(t, 1.6) / 1.6, y = -2 + 16 * k;
  px(c, 100, y, 5, 5, C2.drop, 1 - k);
  px(c, 101, y - 3, 3, 3, C2.drop, 1 - k);
}

// Caneca na mão direita (no espaço do corpo, seguindo a mão).
function drawCoffee(c, t) {
  const sip = sipOf(t), hx = 85 + 6 + 20, hy = 22 + (6 - 16 * sip);
  px(c, hx, hy - 4, 16, 18, C2.white);                 // caneca
  px(c, hx + 16, hy + 1, 5, 9, C2.white);              // asa
  px(c, hx + 2, hy - 4, 12, 3, C2.coffee);             // café
  for (let i = 0; i < 2; i++) {                        // fumacinha
    const k = fmod(t * 0.9 + i * 0.5, 1);
    px(c, hx + 4 + i * 6 + 2 * Math.sin(k * 6), hy - 10 - 18 * k, 3, 5, C2.white, (1 - k) * 0.8);
  }
}

// Tigela na frente com comida e fumacinha; colher na mão direita.
function drawLunch(c, t) {
  const bite = Math.max(0, Math.sin((t * 2 * Math.PI) / 1.1));
  px(c, 24, 44, 60, 6, C2.green);                      // comida
  px(c, 38, 42, 10, 4, C2.red);
  px(c, 58, 41, 9, 5, C2.gold);
  px(c, 20, 48, 68, 10, C2.white);                     // tigela
  px(c, 28, 58, 52, 6, C2.white);
  const sx = 70, sy = 30 - 14 * bite;
  px(c, sx, sy, 4, 18, "#A7AFB8");                     // colher
  px(c, sx - 2, sy - 4, 8, 6, "#A7AFB8");
  for (let i = 0; i < 3; i++) {
    const k = fmod(t * 0.8 + i / 3, 1);
    px(c, 32 + i * 16 + 2 * Math.sin(k * 7), 36 - 26 * k, 3, 5, C2.white, (1 - k) * 0.7);
  }
}

// Um raio voando da direita até o Claudinho, uma vez a cada 1,2 s.
function drawBolt(c, t) {
  const k = fmod(t, 1.2) / 0.55;
  if (k >= 1) return;
  const x = 190 - 120 * power2InOut(Math.min(1, k)), y = 8;
  for (const r of [[6, 0, 8, 6], [3, 6, 8, 6], [0, 12, 14, 5], [6, 17, 7, 6], [4, 23, 6, 6]]) px(c, x + r[0], y + r[1], r[2], r[3], C2.gold);
}

// Notinhas musicais subindo.
function drawNotes(c, t) {
  for (let i = 0; i < 2; i++) {
    const k = fmod(t / 1.8 + i * 0.5, 1);
    const a = k < 0.2 ? k / 0.2 : k > 0.7 ? (1 - k) / 0.3 : 1;
    const col = i === 0 ? C2.gold : C2.blue;
    const x = 104 + i * 14 + 4 * Math.sin(k * 6), y = 10 - 40 * k;
    px(c, x, y + 8, 7, 6, col, a);                     // cabeça da nota
    px(c, x + 5, y - 4, 2, 13, col, a);                // haste
    px(c, x + 5, y - 4, 6, 3, col, a);                 // bandeirinha
  }
}

// Uma lágrima descendo do olho direito.
function drawTear(c, t) {
  const k = fmod(t, 2.4) / 2.4;
  if (k >= 0.8) return;
  px(c, 84, 28 + 22 * k, 5, 6, C2.drop, k < 0.6 ? 1 : (0.8 - k) / 0.2);
}

// Gotas de chuva pelo palco (atrás do Claudinho).
function drawRain(c, t) {
  for (let i = 0; i < 14; i++) {
    const x = -30 + ((i * 37) % 260), k = fmod(t * 1.4 + i * 0.37, 1);
    px(c, x - 6 * k, -40 + 128 * k, 2, 7, C2.drop, 0.6);
  }
}

// Guarda-chuva na mão esquerda, aberto sobre a cabeça.
function drawUmbrella(c) {
  const canopy = "#6FB7E8", stripe = "#F4F1EA", handle = "#5A4636";
  px(c, 2, -24, 3, 50, handle);                        // cabo até a mão esquerda
  px(c, 2, 26, 8, 3, handle);                          // gancho
  px(c, -28, -26, 64, 6, canopy);
  px(c, -20, -32, 48, 6, canopy);
  px(c, -8, -37, 24, 5, canopy);
  px(c, 1, -41, 5, 4, handle);                         // ponta
  for (const x of [-22, -4, 14]) px(c, x, -26, 6, 6, stripe);
}

// Chapéus e máscaras das datas especiais, no espaço do corpo (corpo em x 11…96, y 0…60).
function drawCostume(c, k, p) {
  switch (k) {
    case "party": {
      const rows = [[6, -30], [14, -24], [22, -18], [30, -12], [38, -6]];
      rows.forEach((r, i) => px(c, 53.5 - r[0] / 2, r[1], r[0], 6, i % 2 === 0 ? C2.gold : C2.blue));
      px(c, 49.5, -37, 8, 7, C2.pink);
      break;
    }
    case "santa":
      px(c, 22, -14, 64, 8, C2.red);
      px(c, 32, -21, 46, 7, C2.red);
      px(c, 46, -27, 34, 6, C2.red);
      px(c, 74, -24, 16, 6, C2.red);                   // ponta caindo pra direita
      px(c, 88, -27, 10, 10, C2.white);                // pompom
      px(c, 14, -6, 80, 8, C2.white);                  // aba
      break;
    case "straw":
      px(c, 26, -18, 56, 12, C2.straw);
      px(c, 26, -10, 56, 4, C2.red);                   // fita
      px(c, -4, -6, 116, 6, C2.strawDark);             // aba
      px(c, 34, -16, 5, 4, C2.strawDark); px(c, 62, -15, 5, 4, C2.strawDark);
      break;
    case "witch":
      px(c, 30, -12, 48, 7, C2.night);
      px(c, 38, -19, 32, 7, C2.night);
      px(c, 46, -26, 18, 7, C2.night);
      px(c, 54, -32, 12, 6, C2.night);
      px(c, 62, -36, 8, 5, C2.night);                  // ponta torta
      px(c, 30, -9, 48, 4, C2.orange);                 // fita
      px(c, 0, -5, 108, 5, C2.night);                  // aba
      break;
    case "crown":
      px(c, 22, -8, 64, 8, C2.gold);
      for (const x of [22, 48.5, 75]) px(c, x, -16, 10, 8, C2.gold);
      px(c, 50, -6, 7, 5, C2.red);
      px(c, 28, -5, 5, 4, C2.blue); px(c, 74, -5, 5, 4, C2.blue);
      break;
    case "mask":
      px(c, 13, 8, 82, 19, C2.purple);
      px(c, 13, 8, 82, 3, C2.gold);
      px(c, 90, -14, 7, 22, C2.pink);                  // pena
      px(c, 96, -18, 6, 14, C2.gold);
      drawEyesOnTop(c, p);
      break;
    case "bunny":
      for (const x of [26, 70]) { px(c, x, -30, 12, 30, C2.white); px(c, x + 3, -26, 6, 22, C2.pink); }
      break;
  }
}

// A máscara cobre o rosto; os olhos aparecem pelos furos.
function drawEyesOnTop(c, p) {
  c.fillStyle = C.clay;                                // os furos mostram o rosto
  for (const ex of [20, 76]) c.fillRect(ex + p.eyeDX - 2, 12 + p.eyeDY - 2, 15, 15);
  c.fillStyle = C.eye;
  for (const ex of [20, 76]) c.fillRect(ex + p.eyeDX, 12 + p.eyeDY, 11, 11 * p.blink);
}

// Peças do guarda-roupa, no espaço do corpo (corpo x 11…96, y 0…60; olhos em y 12…23).
function drawAccessory(c, a, p) {
  const ex = p.eyeDX, ey = p.eyeDY;
  switch (a) {
    case "cap":
      px(c, 22, -13, 62, 13, "#3E6FB0");
      px(c, 70, -4, 40, 5, "#2F558A");                 // aba pra direita
      px(c, 48, -17, 10, 4, "#2F558A");                // botão
      break;
    case "beanie":
      [-16, -11, -6].forEach((y, i) => px(c, 20, y, 68, 5, i % 2 === 0 ? C2.red : C2.white));
      px(c, 16, -2, 76, 5, C2.red);
      px(c, 47, -23, 12, 8, C2.white);                 // pompom
      break;
    case "headphones":
      px(c, 16, -10, 76, 5, "#3A3A3A");                // arco
      px(c, 12, -6, 5, 12, "#3A3A3A"); px(c, 91, -6, 5, 12, "#3A3A3A");
      px(c, 5, 4, 12, 22, "#2A2A2A"); px(c, 91, 4, 12, 22, "#2A2A2A");
      px(c, 7, 8, 4, 14, C2.pink); px(c, 97, 8, 4, 14, C2.pink);
      break;
    case "flower":
      px(c, 14, -12, 8, 6, C2.pink); px(c, 26, -12, 8, 6, C2.pink);
      px(c, 20, -18, 8, 6, C2.pink); px(c, 20, -6, 8, 6, C2.pink);
      px(c, 20, -12, 8, 6, C2.gold);
      px(c, 30, -4, 6, 4, C2.green);
      break;
    case "sunglasses": {
      const k = "#151515";
      px(c, 15 + ex, 9 + ey, 22, 15, k); px(c, 71 + ex, 9 + ey, 22, 15, k);
      px(c, 37 + ex, 12 + ey, 34, 3, k);               // ponte
      px(c, 11, 11 + ey, 4, 3, k); px(c, 93, 11 + ey, 4, 3, k);   // hastes
      px(c, 18 + ex, 11 + ey, 5, 3, "#6A6A6A"); px(c, 74 + ex, 11 + ey, 5, 3, "#6A6A6A");   // brilho
      break;
    }
    case "nerdGlasses": {
      const k = "#1E1E1E";
      for (const x of [15, 71]) {
        px(c, x + ex, 7 + ey, 21, 3, k); px(c, x + ex, 26 + ey, 21, 3, k);
        px(c, x + ex, 7 + ey, 3, 22, k); px(c, x + 18 + ex, 7 + ey, 3, 22, k);
      }
      px(c, 36 + ex, 14 + ey, 35, 3, k);
      break;
    }
    case "scarf":
      px(c, 9, 46, 90, 10, C2.red);
      for (const x of [20, 44, 68, 88]) px(c, x, 46, 6, 10, C2.white);
      px(c, 70, 56, 12, 18, C2.red);                   // a ponta pendurada
      px(c, 70, 66, 12, 4, C2.white);
      break;
    case "bowtie":
      px(c, 38, 44, 14, 14, "#7D4CA8"); px(c, 56, 44, 14, 14, "#7D4CA8");
      px(c, 50, 47, 8, 8, "#5E3585");
      break;
  }
}

// Ordem igual à versão Mac: special (sem dança) → cochilo → música → saudade → dança → mood.
function drawStage(c, sc, stayPut) {
  costume = sc.costume; accessories = sc.accessories;
  umbrella = sc.rain && sc.special == null && sc.dance == null;
  if (sc.rain) drawRain(c, sc.t);
  drawScene(c, sc, stayPut);
  if (sc.sweat) drawSweat(c, sc.t);                    // por cima de tudo
}

function drawScene(c, sc, stayPut) {
  const t = sc.t;
  if (sc.special != null && sc.dance == null) {
    const u = sc.specialT;
    switch (sc.special) {
      case "coffee": drawMascot(c, coffeePose(u), null, (c) => drawCoffee(c, u)); return;
      case "lunch": drawMascot(c, lunchPose(u), null, (c) => drawLunch(c, u)); return;
      case "charge": drawBolt(c, u); drawMascot(c, chargePose(u)); return;
      case "facepalm": drawMascot(c, facepalmPose(u), null, (c) => drawPalm(c, u)); return;
    }
    // special desconhecido: segue a cena normal
  }
  if (sc.mood === "idle" && sc.sleeping) { drawMascot(c, sleepPose(t)); drawZzz(c, t); return; }
  if (sc.mood === "idle" && sc.dance == null && sc.music) { drawMascot(c, musicPose(t)); drawNotes(c, t); return; }
  if (sc.mood === "idle" && sc.dance == null && sc.sad) { drawMascot(c, sadPose(t), null, (c) => drawTear(c, t)); return; }
  if (sc.dance != null) {
    if (!sc.plain) drawConfetti(c, sc.dance);
    drawMascot(c, dancePose(sc.danceStyle, sc.dance));
    return;
  }
  switch (sc.mood) {
    case "idle": { const p = idlePose(t); if (stayPut) p.gx = 0; drawMascot(c, p); break; }
    case "waiting": drawMascot(c, waitingPose(t)); drawBubble(c, t); break;
    case "working": if (!stayPut) drawWall(c, t); drawMascot(c, workingPose(t), drawHammer); drawSparks(c, t); break;
    case "done":
      drawConfetti(c, t);
      if (t < celebrateDuration) drawStompSprite(c, Math.floor(t / stompFrame) % 8);
      else { const tf = t - celebrateDuration; drawMascot(c, flagPose(tf), null, (c) => drawFlag(c, tf)); }
      break;
  }
}

// Completa a cena com os padrões, pra quem só manda { mood, t, sleeping } continuar funcionando.
function normalize(scene) {
  const s = scene || {};
  return {
    mood: s.mood || "idle", t: +s.t || 0, sleeping: !!s.sleeping,
    dance: s.dance == null || Number.isNaN(+s.dance) ? null : +s.dance, danceStyle: +s.danceStyle || 0,
    costume: s.costume || null, accessories: Array.isArray(s.accessories) ? s.accessories : [],
    special: s.special || null, specialT: +s.specialT || 0,
    rain: !!s.rain, music: !!s.music, sad: !!s.sad, sweat: !!s.sweat, plain: !!s.plain,
  };
}

/**
 * Desenha a cena centralizada no retângulo (em pixels CSS).
 * scene = { mood, t, sleeping?, dance?, danceStyle?, costume?, accessories?, special?, specialT?,
 *           rain?, music?, sad?, sweat?, plain? } — ver docs/CONTRATO.md, seção 1.
 */
export function drawCentered(ctx, x, y, w, h, scene, { stayPut = true, light = false } = {}) {
  onLight = light;
  const sc = normalize(scene);
  const top = viewTop(sc), s = h / (G.ground + 3 - top);
  ctx.save();
  ctx.beginPath(); ctx.rect(x, y, w, h); ctx.clip();
  ctx.translate(x + w / 2 - G.bodyMidX * s, y - top * s);
  ctx.scale(s, s);
  drawStage(ctx, sc, stayPut);
  ctx.restore();
}

export { danceDuration, danceStyles };
