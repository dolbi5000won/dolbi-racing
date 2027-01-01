// 배경 음악을 만든다. 가락, 화음, 북을 여기에 적고 소리도 직접 합성하므로 외부 음원을 쓰지 않는다.
// node tools/make_music.js [곡 이름…]   (ffmpeg 필요) → assets/music/*.ogg
const fs = require("fs"), path = require("path"), os = require("os"), { execFileSync } = require("child_process");
const RATE = 44100, OUT = path.join(__dirname, "..", "assets", "music");

const SCALES = { major: [0, 2, 4, 5, 7, 9, 11], minor: [0, 2, 3, 5, 7, 8, 10], dorian: [0, 2, 3, 5, 7, 9, 10], mixo: [0, 2, 4, 5, 7, 9, 10] };

// 가락은 한 마디에 여덟 칸이다. 숫자는 음계의 몇째 음, '는 한 옥타브 위, ,는 아래, .는 앞 음을 끌기, -는 쉼.
// form의 글자마다 한 토막(가락과 화음)을 연주하고, layers는 그 토막에 나오는 악기다.
const SONGS = {
  menu: { bpm: 104, root: 50, scale: "major", swing: 0.12, drums: "pop", lead: "epiano", comp: "guitar", gain: 0.9,
    parts: {
      A: { chords: "4 5 3 6 4 5 1 1", tune: "6 . 5 6 1' . 5 .|7 . 6 5 2 . 5 .|5 . 3 5 7 . 6 5|6 . . . - 3 5 6|6 . 5 6 1' . 2' .|3' . 2' 1' 7 . 5 .|1' . . . . . 5 6|1' . . . - - - -" },
      B: { chords: "2 5 1 6 2 5 1 1", tune: "4 . 6 1' 2' . 1' 6|5 . 7 2' 4' . 2' .|3' . 2' 1' 5 . . .|3' . 2' 1' 6 . . .|4 . 6 1' 2' . 4' .|3' . 2' . 1' . 7 .|1' . . 5 . . 3 .|5 . . . - - - -" } },
    form: ["A:cbdp", "A:cbdpm", "B:cbdpm", "A:cbdpmh"] },
  coast: { bpm: 138, root: 52, scale: "major", drums: "rock", lead: "lead", comp: "power", gain: 1.0,
    parts: {
      A: { chords: "1 5 6 4 1 5 4 4", tune: "1' . 5 1' 2' . 3' .|2' . 7 5 . . 5 .|6 . 1' 2' 3' . 2' 1'|6 . . 5 6 . 1' .|1' . 5 1' 2' . 3' .|5' . 3' 2' . . 7 .|1' . . 6 4 . 6 1'|2' . . . - - 5 5" },
      B: { chords: "4 5 3 6 4 5 1 1", tune: "6 6 1' 6 4' . 3' .|2' 2' 7 5 2' . 1' .|7 7 5 3 7 . 5 .|6 . 1' . 3' . . .|4' . 3' 2' 1' . 6 .|2' . 1' 7 5 . 7 .|1' . . . 5 . 3 .|1 . . . - - 5 5" } },
    form: ["A:cbd", "A:cbdm", "B:cbdmp", "A:cbdmh", "B:cbdpmh"] },
  autumn: { bpm: 126, root: 50, scale: "minor", drums: "rock", lead: "pluck", comp: "guitar", gain: 1.0,  // 가야금처럼 뜯는 다섯 음 가락
    parts: {
      A: { chords: "1 1 7 7 4 4 1 1", tune: "1 . 3 4 5 . 4 5|7 5 4 3 1 . . .|7, . 1 3 4 . 3 4|5 4 3 1 7, . . .|4 . 5 7 1' . 7 5|7 . 5 4 5 . 4 3|1 . 3 4 3 1 7, 1|1 . . . - - 1 3" },
      B: { chords: "6 7 1 1 6 7 1 5", tune: "1' . . 7 5 . 7 .|1' . 3' 1' 7 . 5 .|5 . 7 5 4 . 3 4|5 . . . - 5 7 1'|3' . . 1' 7 . 1' .|7 5 4 5 7 . 5 .|4 . 5 4 3 . 1 .|7, . 1 . 2 . . ." } },
    form: ["A:cbd", "A:cbdm", "B:cbdmp", "A:cbdmh", "B:cbdmph"] },
  coal: { bpm: 148, root: 45, scale: "minor", drums: "drive", lead: "lead", comp: "power", gain: 1.0,
    parts: {
      A: { chords: "1 1 6 7 1 1 6 5", tune: "1' . 1' 7 1' . 3' .|2' . 1' 7 5 . . .|6 . 6 7 1' . 6 .|7 . 1' 7 5 . 7 .|1' . 1' 7 1' . 5' .|4' . 3' 2' 1' . . .|3' . 2' 1' 6 . 1' .|7 . . . - - 5 7" },
      B: { chords: "4 4 1 1 6 7 5 5", tune: "4' . 3' 1' 4' . . .|4' 5' 4' 3' 1' . . .|3' . 1' 5 3' . . .|3' 4' 3' 1' 7 . . .|1' . 6 1' 3' . 1' .|2' . 7 2' 4' . 2' .|5' . . 4' 2' . 7 .|5 . . . - - 5 7" } },
    form: ["A:cbd", "A:cbdm", "B:cbdmp", "A:cbdmh", "A:cbdm", "B:cbdmph"] },
  hangang: { bpm: 116, root: 45, scale: "minor", drums: "synth", lead: "lead", comp: "arp", gain: 0.95,
    parts: {
      A: { chords: "6 7 1 1 6 7 3 3", tune: "1' . . 3' . . 2' .|2' . . 7 . . 5 .|3' . . . 2' 1' 7 1'|5 . . . - - - -|1' . . 3' . . 4' .|5' . . 4' . . 2' .|3' . . . 2' . 7 .|5 . . . - - - -" },
      B: { chords: "4 1 6 7 4 1 5 5", tune: "4' . 3' 4' 1' . . .|3' . 2' 3' 1' . 5 .|6 . 1' . 3' . 1' .|2' . . . 7 . 2' .|4' . 3' 4' 6' . . .|5' . 3' . 1' . . .|2' . . 7 . . 5 .|7 . . . - - - -" } },
    form: ["A:cbdp", "A:cbdpm", "B:cbdpm", "A:cbdpmh"] },
  jeju: { bpm: 122, root: 53, scale: "major", drums: "pop", lead: "marimba", comp: "guitar", gain: 1.0,
    parts: {
      A: { chords: "1 4 1 5 1 4 5 1", tune: "5 . 3 5 6 5 3 .|1' . 6 . 4 . 6 .|5 . 3 5 1' . 3' .|2' . . 1' 7 . 5 .|5 . 3 5 6 5 3 .|1' . 6 1' 4' . 3' .|2' . 5 . 7 . 2' .|1' . . . - - - -" },
      B: { chords: "6 3 4 1 6 3 2 5", tune: "3' . 1' . 6 . 1' .|2' . 7 . 5 . 7 .|1' . 6 . 4 . 6 .|5 . 3 . 1 . 3 5|3' . 1' 3' 5' . 3' .|2' . 7 2' 3' . 2' .|1' . 2' . 4' . 2' .|7 . . . - - 5 6" } },
    form: ["A:cbd", "A:cbdm", "B:cbdmp", "A:cbdmph", "B:cbdmp"] },
  neon: { bpm: 120, root: 49, scale: "major", swing: 0.05, drums: "synth", lead: "lead", comp: "epchord", gain: 1.0,  // 비 갠 밤거리에 어울리는 시티팝
    parts: {
      A: { chords: "4 5 3 6 2 5 1 1", tune: "- 3' 3' 2' 1' . 6 .|2' . 1' 7 5 . . .|- 5 7 2' 3' . 2' 7|1' . . 6 . . 5 6|1' . 1' 2' 4' . 3' .|2' . 3' 2' 7 . 5 .|3' . 2' 1' 5 . 1' .|1' . . . - - - -" },
      B: { chords: "6 3 4 1 6 3 4 5", tune: "6 . 1' 3' . 5' . .|5' . 3' 2' 7 . . .|6 . 1' 3' . 4' . 3'|3' . . 2' 1' . 5 .|6 . 1' 3' . 5' . 6'|5' . . 3' 2' . 7 .|1' . 6 1' 3' . 4' .|2' . . . - - 5 6" } },
    form: ["A:cbdp", "A:cbdm", "B:cbdmp", "A:cbdmh", "B:cbdmph"] },
  snow: { bpm: 132, root: 50, scale: "mixo", drums: "rock", lead: "marimba", comp: "arp", gain: 1.0,  // 언 호수 위로 번지는 종소리
    parts: {
      A: { chords: "1 5 4 1 1 7 4 5", tune: "3' . 5' . 3' . 1' .|2' . 1' 7 5 . . .|6 . 1' . 4' . 3' 1'|3' . . . - 5 1' 2'|3' . 5' . 6' . 5' .|4' . 2' . 7 . 2' .|1' . 6 1' 4' . 3' .|2' . . . - - 1' 2'" },
      B: { chords: "4 7 1 6 4 7 5 5", tune: "4' . 6' . 4' . 1' .|2' . 4' 2' 7 . . .|3' . 5' 3' 1' . 5 .|6 . 1' . 3' . . .|4' 3' 4' 6' . . 4' .|2' . 7 2' 4' . 3' .|2' . . 5 7 . 2' .|5' . . . - - 1' 2'" } },
    form: ["A:cbd", "A:cbdm", "B:cbdmp", "A:cbdmph", "B:cbdmph"] },
  world: { bpm: 126, root: 48, scale: "major", drums: "synth", lead: "lead", comp: "arp", gain: 1.0,  // 비행기가 떠오르듯 차츰 높아지는 가락
    parts: {
      A: { chords: "6 4 1 5 6 4 5 5", tune: "6 . 1' . 3' . 2' 1'|6 . 1' . 4' . 3' .|5 . 1' 2' 3' . 5' .|2' . . 1' 7 . 5 .|6 . 1' . 3' . 2' 1'|4' . 3' 1' 6 . 1' .|2' . 3' 2' 7 . 2' .|5 . . . - - 5 7" },
      B: { chords: "4 5 3 6 4 5 1 1", tune: "1' . 4' . 6' . 5' 4'|5' . . 2' 7 . 2' .|3' . 5' . 7' . 5' .|6' . 5' 3' 1' . . .|4' . 6' 5' 4' . 1' .|2' . 5' 4' 2' . 7 .|3' . 2' 3' 1' . 5 .|1' . . . - - 5 7" } },
    form: ["A:cbd", "A:cbdm", "B:cbdmp", "A:cbdmh", "B:cbdmph"] },
  drive_day: { bpm: 88, root: 48, scale: "major", swing: 0.16, drums: "soft", lead: "epiano", comp: "epchord", gain: 0.95,
    parts: {
      A: { chords: "4 3 2 1 4 3 2 5", tune: "- - 5 6 1' . 3' .|2' . . 1' 7 . 5 .|- - 4 6 1' . 2' .|7 . . 5 3 . . .|- - 5 6 1' . 5' .|3' . . 2' 7 . 1' .|6 . 1' . 2' . 4' .|2' . . . - - - -" },
      B: { chords: "6 2 5 1 6 2 5 5", tune: "3' . . 1' 6 . . .|4 . 6 . 1' . 6 .|7 . . 5 2' . . .|1' . 7 . 5 . 3 .|3' . . 5' 3' . 1' .|2' . 1' . 6 . 4 .|5 . . . 6 . 7 .|5 . . . - - - -" } },
    form: ["A:cbdp", "A:cbdpm", "B:cbdpm"] },
  drive_night: { bpm: 80, root: 45, scale: "dorian", swing: 0.18, drums: "soft", lead: "soft", comp: "epchord", gain: 0.95,
    parts: {
      A: { chords: "1 4 1 4 6 5 1 1", tune: "5 . . . 7 . 5 .|4 . . 3 1 . . .|- - 3 4 5 . 7 .|1' . . . 6 . . .|7 . . . 1' . 3' .|2' . . 7 5 . . .|5 . 4 . 3 . 7, .|1 . . . - - - -" },
      B: { chords: "3 7 1 4 3 7 4 5", tune: "3' . . 2' 7 . 5 .|4' . . 3' 2' . . .|3' . 1' . 5 . 7 .|6 . . . - - - -|3' . . 2' 7 . 5 .|2' . . 1' 7 . . .|1' . 6 . 4 . 6 .|5 . . . - - - -" } },
    form: ["A:cbdp", "A:cbdpm", "B:cbdpm"] },
};

const hz = n => 440 * Math.pow(2, (n - 69) / 12);
let seed = 1;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const noise = () => rnd() * 2 - 1;

class Mix {
  constructor(n) { this.n = n; this.l = new Float32Array(n); this.r = new Float32Array(n); }
  // 끝을 넘는 소리는 처음으로 이어 붙여, 반복할 때 이음매가 없게 한다.
  add(at, mono, gain, pan = 0) {
    const a = Math.round(at * RATE), gl = gain * Math.cos((pan + 1) * Math.PI / 4), gr = gain * Math.sin((pan + 1) * Math.PI / 4);
    for (let i = 0; i < mono.length; i++) { const k = (a + i) % this.n; this.l[k] += mono[i] * gl; this.r[k] += mono[i] * gr; }
  }
}

const cache = new Map();
const once = (key, make) => { if (!cache.has(key)) cache.set(key, make()); return cache.get(key); };
const env = (t, len, a, r) => Math.min(t / a, 1) * Math.min(Math.max((len + r - t) / r, 0), 1);

// 악기. 모두 (음 높이, 길이)를 받아 한 음의 파형을 돌려준다.
const VOICES = {
  lead(note, len) {  // 톱니파 두 개를 살짝 어긋나게 겹치고 늦게 떨림을 준다
    const n = ((len + 0.12) * RATE) | 0, out = new Float32Array(n); let p = 0, q = 0, lo = 0, lo2 = 0;
    for (let i = 0; i < n; i++) {
      const t = i / RATE, vib = 1 + 0.006 * Math.sin(35 * t) * Math.min(Math.max(t - 0.18, 0) * 5, 1), f = hz(note) * vib;
      p = (p + f / RATE) % 1; q = (q + f * 1.006 / RATE) % 1;
      const raw = Math.tanh((p * 2 - 1 + q * 2 - 1) * 0.9), cut = 0.10 + 0.22 * Math.exp(-t * 6);
      lo += (raw - lo) * cut; lo2 += (lo - lo2) * cut; out[i] = lo2 * env(t, len, 0.008, 0.10) * 0.62;
    }
    return out;
  },
  soft(note, len) {
    const n = ((len + 0.5) * RATE) | 0, out = new Float32Array(n); let ph = 0;
    for (let i = 0; i < n; i++) {
      const t = i / RATE; ph += TAU * hz(note) * (1 + 0.005 * Math.sin(30 * t) * Math.min(t * 2, 1)) / RATE;
      out[i] = (Math.sin(ph) + 0.22 * Math.sin(2 * ph) + 0.10 * Math.sin(3 * ph)) * env(t, len, 0.05, 0.4) * 0.5;
    }
    return out;
  },
  epiano(note, len) {
    const n = ((len + 0.5) * RATE) | 0, out = new Float32Array(n), w = TAU * hz(note);
    for (let i = 0; i < n; i++) {
      const t = i / RATE, m = 1.5 * Math.exp(-t * 5) + 0.25;
      out[i] = (Math.sin(w * t + m * Math.sin(w * t)) + 0.18 * Math.sin(w * 14 * t) * Math.exp(-t * 28)) * Math.exp(-t * 1.6) * env(t, len, 0.003, 0.35) * 0.6;
    }
    return out;
  },
  marimba(note, len) {
    const n = (0.9 * RATE) | 0, out = new Float32Array(n), w = TAU * hz(note);
    for (let i = 0; i < n; i++) { const t = i / RATE; out[i] = (Math.sin(w * t) * Math.exp(-t * 5) + 0.45 * Math.sin(w * 3.98 * t) * Math.exp(-t * 16)) * Math.min(t * 700, 1) * env(t, 0.7, 0.001, 0.2) * 0.75; }
    return out;
  },
  pluck(note, len) { return string(note, Math.max(len, 0.5) + 0.7, 0.9965, 0.75, true); },
  guitar(note, len) { return string(note, len + 0.12, 0.990, 0.5, false); },
  bass(note, len) {
    const n = ((len + 0.05) * RATE) | 0, out = new Float32Array(n); let p = 0, lo = 0;
    for (let i = 0; i < n; i++) {
      const t = i / RATE; p = (p + hz(note) / RATE) % 1;
      lo += ((p * 2 - 1) - lo) * (0.03 + 0.10 * Math.exp(-t * 9));
      out[i] = Math.tanh((lo * 1.3 + 0.7 * Math.sin(TAU * p)) * 1.2) * env(t, len, 0.004, 0.04) * 0.6;
    }
    return out;
  },
  pad(note, len) {
    const n = ((len + 0.8) * RATE) | 0, out = new Float32Array(n), ph = [rnd(), rnd(), rnd()]; let lo = 0, lo2 = 0;
    for (let i = 0; i < n; i++) {
      let v = 0; for (let k = 0; k < 3; k++) { ph[k] = (ph[k] + hz(note) * (1 + (k - 1) * 0.004) / RATE) % 1; v += ph[k] * 2 - 1; }
      lo += (v / 3 - lo) * 0.06; lo2 += (lo - lo2) * 0.06; out[i] = lo2 * env(i / RATE, len, 0.35, 0.7) * 0.8;
    }
    return out;
  },
  arp(note, len) {
    const n = ((len + 0.15) * RATE) | 0, out = new Float32Array(n); let p = 0, lo = 0;
    for (let i = 0; i < n; i++) { const t = i / RATE; p = (p + hz(note) / RATE) % 1; lo += ((p < 0.35 ? 1 : -1) - lo) * (0.05 + 0.28 * Math.exp(-t * 14)); out[i] = lo * Math.exp(-t * 7) * Math.min(t * 500, 1) * 0.5; }
    return out;
  },
};
const TAU = Math.PI * 2;

// 줄을 뜯는 소리. bend를 켜면 가야금처럼 음이 살짝 흘러내린다.
function string(note, len, keep, bright, bend) {
  const n = (len * RATE) | 0, out = new Float32Array(n), size = RATE / hz(note) - 0.38, buf = new Float32Array(Math.ceil(size) + 4);
  let lo = 0; for (let i = 0; i < buf.length; i++) { lo += (noise() - lo) * bright; buf[i] = lo; }
  const line = new Float32Array(n + buf.length); line.set(buf);
  for (let i = 0; i < n; i++) {
    const d = size * (bend ? 1 - 0.012 * Math.exp(-i / RATE * 16) : 1), at = i + buf.length - d, a = at | 0, f = at - a;
    const v = line[a] * (1 - f) + line[a + 1] * f, w = a > 0 ? line[a - 1] * (1 - f) + line[a] * f : v;
    line[i + buf.length] = (v * 0.62 + w * 0.38) * keep; out[i] = v * Math.min((n - i) / 800, 1) * 0.8;
  }
  return out;
}

const DRUM = {
  kick: () => shape(0.32, (t, s) => { s.p = (s.p || 0) + TAU * (46 + 120 * Math.exp(-t * 32)) / RATE; return Math.sin(s.p) * Math.exp(-t * 11) + noise() * 0.25 * Math.exp(-t * 300); }),
  snare: () => shape(0.26, (t, s) => { const x = noise(); const h = x - (s.x || 0); s.x = x; return h * 0.42 * Math.exp(-t * 17) + Math.sin(TAU * 190 * t) * 0.5 * Math.exp(-t * 26); }),
  clap: () => shape(0.3, (t, s) => { const x = noise(); s.l = (s.l || 0) + (x - (s.l || 0)) * 0.35; const e = t < 0.03 ? Math.exp(-(t % 0.011) * 260) : Math.exp(-(t - 0.03) * 16); return (x - s.l) * e * 0.55; }),
  rim: () => shape(0.09, t => (Math.sin(TAU * 820 * t) * 0.6 + noise() * 0.25) * Math.exp(-t * 70)),
  hat: () => shape(0.06, (t, s) => { const x = noise(); const h = x - (s.x || 0); s.x = x; return h * 0.4 * Math.exp(-t * 75); }),
  open: () => shape(0.3, (t, s) => { const x = noise(); const h = x - (s.x || 0); s.x = x; return h * 0.36 * Math.exp(-t * 13); }),
  tom: () => shape(0.35, (t, s) => { s.p = (s.p || 0) + TAU * (95 + 70 * Math.exp(-t * 18)) / RATE; return Math.sin(s.p) * Math.exp(-t * 9) * 0.8; }),
  crash: () => shape(1.8, (t, s) => { const x = noise(); const h = x - (s.x || 0); s.x = x; return h * 0.4 * Math.exp(-t * 2.6); }),
};
function shape(len, f) { const n = (len * RATE) | 0, out = new Float32Array(n), s = {}; for (let i = 0; i < n; i++) out[i] = f(i / RATE, s); return out; }

// 열여섯 칸짜리 북 무늬. 대문자는 세게.
const BEATS = {
  rock: { kick: "K..k..K.K.k...k.", snare: "....S.......S..s", hat: "H.h.H.h.H.h.H.h." },
  drive: { kick: "K..kK...K.kkK...", snare: "....S.......S...", hat: "HhhhHhhhHhhhHhhh" },
  pop: { kick: "K.....k.K.......", snare: "....S.......S...", hat: "H.hhH.h.H.hhH.h." },
  synth: { kick: "K...K...K...K...", clap: "....S.......S...", hat: "..H...H...H...Hh" },
  soft: { kick: "K......k..K.....", rim: "....S.......S...", hat: "h.h.h.h.h.h.h.hh" },
};
const HITS = { kick: [0.85, 0], snare: [0.6, 0.05], clap: [0.55, -0.05], rim: [0.4, 0.15], hat: [0.24, 0.3] };

function parseTune(text) {  // [칸, 길이, 음]
  const notes = []; text.split("|").forEach((bar, b) => bar.trim().split(/\s+/).forEach((tok, k) => {
    if (tok === ".") { if (notes.length) notes[notes.length - 1][1]++; } else if (tok === "-") notes.push([b * 8 + k, 1, null]);
    else notes.push([b * 8 + k, 1, parseInt(tok) - 1 + 7 * ((tok.match(/'/g) || []).length - (tok.match(/,/g) || []).length)]);
  }));
  return notes.filter(x => x[2] !== null);
}

function render(name) {
  const song = SONGS[name], scale = SCALES[song.scale], beat = 60 / song.bpm, bar = beat * 4;
  const pitch = d => song.root + 12 * Math.floor(d / 7) + scale[((d % 7) + 7) % 7];
  const bars = song.form.length * 8, n = Math.round(bars * bar * RATE);
  const dry = new Mix(n), wet = new Mix(n), echo = new Mix(n);
  seed = 7; cache.clear();
  const play = (voice, note, len) => once(`${voice}:${note}:${len.toFixed(3)}`, () => VOICES[voice](note, len));
  const when = (b, step16) => b * bar + (step16 + (step16 % 2 ? 0 : (step16 % 4 === 2 ? (song.swing || 0) * 2 : 0))) * beat / 4;
  song.form.forEach((entry, f) => {
    const [part, layers] = entry.split(":"), { chords, tune } = song.parts[part], from = f * 8;
    chords.split(" ").forEach((c, i) => {
      const b = from + i, deg = parseInt(c) - 1, tones = [0, 2, 4, 6].map(k => pitch(deg + k)).map(p => { while (p > song.root + 21) p -= 12; while (p < song.root + 9) p += 12; return p; });
      let low = pitch(deg); while (low > 43) low -= 12; while (low < 31) low += 12;
      if (layers.includes("b")) {
        const line = { soft: [[0, 5, 0], [6, 2, 7], [10, 4, 0]], synth: [0, 2, 4, 6, 8, 10, 12, 14].map(s => [s, 1.7, s % 4 === 2 ? 12 : 0]), pop: [[0, 3, 0], [3, 2, 0], [6, 2, 12], [8, 3, 0], [11, 2, 7], [14, 2, 12]] }[song.drums]
          || [0, 2, 4, 6, 8, 10, 12, 14].map(s => [s, 1.8, s === 14 ? 7 : s === 6 ? 12 : 0]);
        for (const [s, l, up] of line) { const v = play("bass", low + up, l * beat / 4); dry.add(when(b, s), v, 0.52); }
      }
      if (layers.includes("c")) {
        if (song.comp === "power") {
          const v = once(`power:${tones[0]}:${low}`, () => { const len = beat * 0.46, a = string(low + 12, len, 0.997, 0.8), b5 = string(low + 19, len, 0.997, 0.8), c8 = string(low + 24, len, 0.997, 0.8); let lo = 0; return a.map((x, k) => { lo += (Math.tanh((x + b5[k] + c8[k]) * 5) - lo) * 0.3; return lo * 0.5; }); });
          for (const s of [0, 2, 4, 6, 8, 10, 12, 14]) { const g = s % 8 === 0 ? 0.27 : 0.18; dry.add(when(b, s), v, g, -0.65); dry.add(when(b, s) + 0.014, v, g, 0.65); }
        } else if (song.comp === "guitar") {
          for (const [s, l, g] of [[0, 3, 1], [3, 1, 0.5], [6, 2, 0.9], [10, 2, 0.9], [12, 1, 0.5], [14, 2, 0.8]])
            tones.slice(0, 3).forEach((p, k) => { const v = play("guitar", p + 12, l * beat / 4); dry.add(when(b, s) + k * 0.009, v, 0.15 * g, -0.45); wet.add(when(b, s) + k * 0.009, v, 0.07 * g, 0.4); });
        } else if (song.comp === "arp") {
          for (let s = 0; s < 16; s++) { const v = play("arp", tones[[0, 1, 2, 3, 2, 1, 2, 3][s % 8]] + (s % 16 > 7 ? 12 : 0) + 12, beat / 4); dry.add(when(b, s), v, 0.13, s % 2 ? 0.5 : -0.5); echo.add(when(b, s), v, 0.07, s % 2 ? -0.5 : 0.5); }
        } else for (const [s, l] of [[0, 6], [7, 7]]) tones.forEach((p, k) => { const v = play("epiano", p, l * beat / 4); dry.add(when(b, s) + k * 0.012, v, 0.13, (k - 1.5) * 0.25); wet.add(when(b, s), v, 0.06, (1.5 - k) * 0.25); });
      }
      if (layers.includes("p")) tones.forEach((p, k) => { const v = play("pad", p + (k === 0 ? 0 : 12), bar); dry.add(b * bar, v, 0.09, (k - 1.5) * 0.5); wet.add(b * bar, v, 0.09, (1.5 - k) * 0.5); });
      if (layers.includes("d")) {
        const beatmap = BEATS[song.drums];
        for (const [drum, row] of Object.entries(beatmap)) [...row].forEach((ch, s) => {
          if (ch === "." || (i === 7 && drum !== "kick" && s >= 12 && song.drums !== "soft")) return;
          const v = once("drum:" + drum, DRUM[drum]), g = HITS[drum][0] * (ch === ch.toUpperCase() ? 1 : 0.5);
          dry.add(when(b, s), v, g, HITS[drum][1]); if (drum === "snare" || drum === "clap" || drum === "rim") wet.add(when(b, s), v, g * 0.25);
        });
        if (i === 7 && song.drums !== "soft") [12, 13, 14, 15].forEach(s => dry.add(when(b, s), once("drum:" + (s % 2 ? "snare" : "tom"), DRUM[s % 2 ? "snare" : "tom"]), 0.4 + 0.05 * (s - 12), (s - 13.5) * 0.3));
        if (i === 0 && song.drums !== "soft") dry.add(b * bar, once("drum:crash", DRUM.crash), 0.22, -0.3);
      }
    });
    if (layers.includes("m") || layers.includes("h")) for (const [at, len, deg] of parseTune(tune)) {
      const t = from * bar + when(0, at * 2), sec = len * beat / 2 * 0.94, up = song.root < 48 ? 12 : 0, v = play(song.lead, pitch(deg) + up, sec);
      const g = { lead: 0.42, soft: 0.34, epiano: 0.40, marimba: 0.46, pluck: 0.50 }[song.lead];
      dry.add(t, v, g, 0.08); wet.add(t, v, g * 0.3); echo.add(t, v, g * 0.28, 0.3);
      if (layers.includes("h")) { const w = play(song.lead, pitch(deg - 2) + up, sec); dry.add(t, w, g * 0.45, -0.4); wet.add(t, w, g * 0.2); }  // 3도 아래 화음
    }
  });
  bounce(dry, echo, beat * 0.75); reverb(dry, wet); master(dry, song.gain);
  const wav = path.join(os.tmpdir(), `dolbi_${name}.wav`); fs.writeFileSync(wav, toWav(dry));
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", path.join(OUT, name + ".ogg")]); fs.unlinkSync(wav);
  let peak = 0, sum = 0; for (let i = 0; i < n; i++) { peak = Math.max(peak, Math.abs(dry.l[i])); sum += dry.l[i] ** 2; }
  console.log(name, (n / RATE).toFixed(1) + "초", "최대", peak.toFixed(2), "평균", (10 * Math.log10(sum / n)).toFixed(1) + "dB");
}

function bounce(dry, src, delay) {
  const d = Math.round(delay * RATE), n = dry.n;
  for (let k = 1; k <= 4; k++) { const g = Math.pow(0.45, k - 1), swap = k % 2; for (let i = 0; i < n; i++) { const j = (i + d * k) % n; dry.l[j] += (swap ? src.r[i] : src.l[i]) * g; dry.r[j] += (swap ? src.l[i] : src.r[i]) * g; } }
}
function reverb(dry, wet) {
  for (const [side, combs] of [["l", [1557, 1617, 1491, 1422]], ["r", [1580, 1640, 1514, 1445]]]) {
    const src = wet[side], out = dry[side], n = dry.n;
    let sum = new Float32Array(n);
    for (const c of combs) { const buf = new Float32Array(c); let lo = 0; for (let i = -RATE * 2; i < n; i++) { const k = (i + n) % n, p = ((i % c) + c) % c, v = buf[p]; lo += (v - lo) * 0.6; buf[p] = src[k] + lo * 0.82; if (i >= 0) sum[i] += v * 0.3; } }
    for (const a of [225, 556]) { const buf = new Float32Array(a), res = new Float32Array(n); for (let i = -a * 40; i < n; i++) { const k = ((i % n) + n) % n, p = ((i % a) + a) % a, v = buf[p], y = v - 0.5 * sum[k]; buf[p] = sum[k] + 0.5 * y; if (i >= 0) res[i] = y; } sum = res; }
    for (let i = 0; i < n; i++) out[i] += sum[i];
  }
}
function master(mix, gain) {
  let sum = 0; for (let i = 0; i < mix.n; i++) sum += mix.l[i] ** 2 + mix.r[i] ** 2;
  const g = 0.17 * gain / Math.sqrt(sum / mix.n / 2);  // 곡마다 크기를 맞춘다
  for (const ch of [mix.l, mix.r]) for (let i = 0; i < mix.n; i++) ch[i] = Math.tanh(ch[i] * g * 1.05) * 0.92;
}
function toWav(mix) {
  const b = Buffer.alloc(44 + mix.n * 4); b.write("RIFF", 0); b.writeUInt32LE(36 + mix.n * 4, 4); b.write("WAVEfmt ", 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22);
  b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34); b.write("data", 36); b.writeUInt32LE(mix.n * 4, 40);
  for (let i = 0; i < mix.n; i++) { b.writeInt16LE(Math.round(mix.l[i] * 32700), 44 + i * 4); b.writeInt16LE(Math.round(mix.r[i] * 32700), 46 + i * 4); }
  return b;
}

fs.mkdirSync(OUT, { recursive: true });
for (const name of process.argv.length > 2 ? process.argv.slice(2) : Object.keys(SONGS)) render(name);
