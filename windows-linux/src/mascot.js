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
const whitePole = () => (onLight ? "#9A9286" : "#FFFFFF");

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

// --- Dança (balanço) ---
const danceDuration = 4.2;
function dancePose(t) {
  const p = pose(); p.eyes = "happy";
  if (t > danceDuration - 0.7) {
    const u = seg(t, danceDuration - 0.7, danceDuration - 0.35);
    p.gy = -12 * Math.sin(u * Math.PI); place(p, [16, -34], [16, -34]); p.bodySY = 1.04; return p;
  }
  const beat = 0.32, swing = Math.sin((t * Math.PI) / beat);
  lean(p, swing * 0.7); p.gx = 9 * swing; p.gy = -7 * Math.abs(swing);
  const k = (swing + 1) / 2;
  place(p, mix([11, 0], [11, -27], k), mix([11, -27], [11, 0], k));
  return p;
}
const mix = (a, b, k) => [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k];
function place(p, l, r) { p.lArm.dx = -l[0]; p.lArm.dy = l[1]; p.rArm.dx = r[0]; p.rArm.dy = r[1]; }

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

function viewTop(sc) {
  if (sc.dance != null) return -40;
  if (sc.sleeping) return -30;
  if (sc.mood !== "done") return G.viewTop;
  if (sc.t <= celebrateDuration) return -80;
  return lerp(-80, -38, power2InOut(seg(sc.t - celebrateDuration, 0, 0.35)));
}

// ---------------------------------------------------------------- desenho
function fill(c, color, x, y, w, h) { c.fillStyle = color; c.fillRect(x, y, w, h); }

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
    c.fillStyle = paper();
    c.fillRect(x, y, s * 3, s); c.fillRect(x + s * 2, y + s, s, s); c.fillRect(x + s, y + s * 2, s, s); c.fillRect(x, y + s * 3, s * 3, s);
  }
  c.globalAlpha = 1;
}

function drawStage(c, sc, stayPut) {
  const t = sc.t;
  if (sc.mood === "idle" && sc.sleeping) { drawMascot(c, sleepPose(t)); drawZzz(c, t); return; }
  if (sc.dance != null) { drawMascot(c, dancePose(sc.dance)); return; }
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

/**
 * Desenha a cena centralizada no retângulo (em pixels CSS).
 * scene = { mood: "idle"|"working"|"waiting"|"done", t: segundos no estado, sleeping?, dance? }
 */
export function drawCentered(ctx, x, y, w, h, scene, { stayPut = true, light = false } = {}) {
  onLight = light;
  const top = viewTop(scene), s = h / (G.ground + 3 - top);
  ctx.save();
  ctx.beginPath(); ctx.rect(x, y, w, h); ctx.clip();
  ctx.translate(x + w / 2 - G.bodyMidX * s, y - top * s);
  ctx.scale(s, s);
  drawStage(ctx, scene, stayPut);
  ctx.restore();
}

export { danceDuration };
