// breakdown.ts -- where the recognizer loses the synth (#447): errors by phoneme class, substitution
// vs deletion, by the neighbouring sounds, and the recognizer's posteriors over each phoneme's known
// samples (tools/voicerender.bas --timings). Pure functions; diagnose.ts runs them over rendered sets.
import { align, stripStress } from "./per.ts";

export const CLASSES: [string, string[]][] = [
  ["vowel", ["AA", "AE", "AH", "AO", "EH", "ER", "IH", "IY", "UH", "UW"]],
  ["diphthong", ["AW", "AY", "EY", "OW", "OY"]],
  ["nasal", ["M", "N", "NG"]],
  ["liquid/glide", ["L", "R", "W", "Y"]],
  ["voiced stop", ["B", "D", "G"]],
  ["voiceless stop", ["P", "T", "K"]],
  ["voiced fricative", ["V", "DH", "Z", "ZH"]],
  ["voiceless fricative", ["F", "TH", "S", "SH"]],
  ["affricate", ["CH", "JH"]],
  ["HH", ["HH"]],
];
export const CLASS_NAMES = CLASSES.map(([c]) => c);
const CLASS_OF = new Map<string, string>(CLASSES.flatMap(([c, ps]) => ps.map((p): [string, string] => [p, c])));

/** The class of a phoneme (stress digit ignored); "other" for anything else. */
export function phoneClass(p: string): string {
  return CLASS_OF.get(p.replace(/[0-9]$/, "")) ?? "other";
}

/** A neighbour: a vowel (or diphthong), a sonorant (nasal, liquid, glide), an obstruent, or a pause / the line's edge. */
export type Ctx = "vowel" | "sonorant" | "obstruent" | "pause";
export const CTXS: Ctx[] = ["vowel", "sonorant", "obstruent", "pause"];

export function ctxOf(p: string): Ctx {
  const c = phoneClass(p);
  if (c === "vowel" || c === "diphthong") return "vowel";
  if (c === "nasal" || c === "liquid/glide") return "sonorant";
  return "obstruent";
}

export interface Outcome {
  ref: string; // expected phoneme, stress stripped
  kind: "eq" | "sub" | "del";
  hyp?: string; // what was heard instead (sub)
  prev: Ctx;
  next: Ctx;
}

/**
 * Each expected phoneme's fate in the alignment with what was recognized (stress stripped), with its
 * neighbours. A pause sits between two phonemes whose timings leave a gap (voicerender leaves pauses
 * out of the phoneme list); without timings only the line's edges count as pauses.
 */
export function outcomes(expected: string[], recognized: string[], timings?: [number, number][]): { outcomes: Outcome[]; insertions: string[] } {
  const ref = stripStress(expected);
  const { ops } = align(ref, stripStress(recognized));
  const pauseBefore = (i: number) => i === 0 || (timings !== undefined && timings[i][0] > timings[i - 1][1]);
  const prevOf = (i: number): Ctx => (pauseBefore(i) ? "pause" : ctxOf(ref[i - 1]));
  const nextOf = (i: number): Ctx => (i === ref.length - 1 || pauseBefore(i + 1) ? "pause" : ctxOf(ref[i + 1]));
  const out: Outcome[] = [];
  const insertions: string[] = [];
  let i = 0;
  for (const op of ops) {
    if (op.op === "ins") { insertions.push(op.hyp); continue; }
    const o: Outcome = { ref: op.ref, kind: op.op, prev: prevOf(i), next: nextOf(i) };
    if (op.op === "sub") o.hyp = op.hyp;
    out.push(o);
    i++;
  }
  return { outcomes: out, insertions };
}

export interface Tally {
  n: number;
  sub: number;
  del: number;
  subs: Map<string, number>; // substitute -> count
}

const newTally = (): Tally => ({ n: 0, sub: 0, del: 0, subs: new Map() });
export const errRate = (t: Tally) => (t.n ? (t.sub + t.del) / t.n : 0);

function bump(t: Tally, o: Outcome) {
  t.n++;
  if (o.kind === "sub") { t.sub++; t.subs.set(o.hyp!, (t.subs.get(o.hyp!) ?? 0) + 1); }
  if (o.kind === "del") t.del++;
}

function get<K, V>(m: Map<K, V>, k: K, make: () => V): V {
  let v = m.get(k);
  if (v === undefined) m.set(k, (v = make()));
  return v;
}

/** Error counts of a set of clips, by phoneme, class and neighbour. */
export class Breakdown {
  n = 0; // expected phonemes
  ins = 0;
  lines = 0;
  all = newTally();
  byPhone = new Map<string, Tally>();
  byClass = new Map<string, Tally>();
  byClassPrev = new Map<string, Map<Ctx, Tally>>();
  byClassNext = new Map<string, Map<Ctx, Tally>>();
  insertions = new Map<string, number>();

  add(r: { outcomes: Outcome[]; insertions: string[] }): void {
    this.lines++;
    for (const o of r.outcomes) {
      const c = phoneClass(o.ref);
      this.n++;
      bump(this.all, o);
      bump(get(this.byPhone, o.ref, newTally), o);
      bump(get(this.byClass, c, newTally), o);
      bump(get(get(this.byClassPrev, c, () => new Map()), o.prev, newTally), o);
      bump(get(get(this.byClassNext, c, () => new Map()), o.next, newTally), o);
    }
    for (const h of r.insertions) { this.ins++; this.insertions.set(h, (this.insertions.get(h) ?? 0) + 1); }
  }

  /** Pooled PER without stress: substitutions, deletions and insertions over expected phonemes. */
  per(): number {
    return this.n ? (this.all.sub + this.all.del + this.ins) / this.n : 0;
  }
}

export function topSubs(t: Tally, k: number): [string, number][] {
  return [...t.subs.entries()].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1)).slice(0, k);
}

// ---- posteriors over known segments ----

/** wav2vec2's frames: 320 samples (20 ms) apart at 16 kHz, each centred 200 samples into its 400-sample window. */
export const FRAME_HOP = 320 / 16000;
export const FRAME_CENTRE = 200 / 16000;

export interface BareMap {
  bare: string[]; // phoneme names, stress stripped
  idOf: Int16Array; // vocab id -> index into bare; -1 for special tokens and the blank
}

/** Group the recognizer's tokens (AA0 AA1 AA2 AA*, ...) by phoneme. */
export function bareMap(vocab: string[]): BareMap {
  const bare: string[] = [];
  const idOf = new Int16Array(vocab.length).fill(-1);
  vocab.forEach((tok, id) => {
    if (!/^[A-Z]+[0-2]?\*?$/.test(tok ?? "")) return;
    const b = tok.replace("*", "").replace(/[0-2]$/, "");
    let k = bare.indexOf(b);
    if (k < 0) { k = bare.length; bare.push(b); }
    idOf[id] = k;
  });
  return { bare, idOf };
}

export interface Posteriors {
  frames: number;
  nBare: number;
  probs: Float32Array; // frames x nBare: each phoneme's probability, its stress variants summed
  blank: Float32Array; // frames: the CTC blank's probability
}

export function framePosteriors(logits: ArrayLike<number>, frames: number, vocabSize: number, map: BareMap, blankId: number): Posteriors {
  const nBare = map.bare.length;
  const probs = new Float32Array(frames * nBare);
  const blank = new Float32Array(frames);
  for (let f = 0; f < frames; f++) {
    let max = -Infinity;
    for (let v = 0; v < vocabSize; v++) max = Math.max(max, logits[f * vocabSize + v]);
    let sum = 0;
    for (let v = 0; v < vocabSize; v++) sum += Math.exp(logits[f * vocabSize + v] - max);
    for (let v = 0; v < vocabSize; v++) {
      const p = Math.exp(logits[f * vocabSize + v] - max) / sum;
      if (v === blankId) blank[f] = p;
      else if (map.idOf[v] >= 0) probs[f * nBare + map.idOf[v]] += p;
    }
  }
  return { frames, nBare, probs, blank };
}

/** A phoneme's (or the blank's, k = -1) probability at time t seconds, linear between frame centres. */
export function probAt(post: Posteriors, k: number, t: number): number {
  const at = (f: number) => (k < 0 ? post.blank[f] : post.probs[f * post.nBare + k]);
  if (post.frames === 0) return 0;
  const x = (t - FRAME_CENTRE) / FRAME_HOP;
  if (x <= 0) return at(0);
  if (x >= post.frames - 1) return at(post.frames - 1);
  const f = Math.floor(x);
  return at(f) + (x - f) * (at(f + 1) - at(f));
}

/** Frames whose centres fall in [t0, t1), or the one nearest the segment's middle when none does. */
export function framesIn(post: Posteriors, t0: number, t1: number): number[] {
  const out: number[] = [];
  for (let f = Math.max(0, Math.ceil((t0 - FRAME_CENTRE) / FRAME_HOP)); f < post.frames; f++) {
    const c = FRAME_CENTRE + f * FRAME_HOP;
    if (c >= t1) break;
    if (c >= t0) out.push(f);
  }
  if (out.length === 0 && post.frames > 0) {
    out.push(Math.min(post.frames - 1, Math.max(0, Math.round(((t0 + t1) / 2 - FRAME_CENTRE) / FRAME_HOP))));
  }
  return out;
}

/** The trajectory's points: 30 ms before the segment, its first, middle and last sixth-centred thirds, 30 ms after. */
export const TRAJ_LABELS = ["-30ms", "onset", "middle", "offset", "+30ms"];
export const NEIGHBOUR_SEC = 0.03;

export interface SegStat {
  ref: string; // expected phoneme, stress stripped
  kind: "eq" | "sub" | "del";
  target: number; // mean probability of the expected phoneme over the segment's frames
  blank: number; // mean probability of the blank over them
  peak: number; // highest probability of the expected phoneme from 30 ms before to 30 ms after the segment
  rival: string; // the other phoneme with the highest mean probability over the segment
  rivalP: number;
  traj: number[]; // the expected phoneme's probability at the TRAJ_LABELS points
}

/** Per expected phoneme with a known segment: what the recognizer believed over it. */
export function segmentStats(post: Posteriors, map: BareMap, ref: string[], seconds: [number, number][], kinds: Outcome["kind"][]): SegStat[] {
  return ref.map((p, i) => {
    const k = map.bare.indexOf(p);
    const [t0, t1] = seconds[i];
    const fr = framesIn(post, t0, t1);
    const mean = (kk: number) => fr.reduce((s, f) => s + (kk < 0 ? post.blank[f] : post.probs[f * post.nBare + kk]), 0) / fr.length;
    let rival = "";
    let rivalP = -1;
    for (let j = 0; j < post.nBare; j++) {
      if (j === k) continue;
      const m = mean(j);
      if (m > rivalP) { rivalP = m; rival = map.bare[j]; }
    }
    let peak = 0;
    if (k >= 0) {
      for (const f of framesIn(post, t0 - NEIGHBOUR_SEC, t1 + NEIGHBOUR_SEC)) peak = Math.max(peak, post.probs[f * post.nBare + k]);
    }
    const d = t1 - t0;
    const pts = [t0 - NEIGHBOUR_SEC, t0 + d / 6, t0 + d / 2, t0 + (5 * d) / 6, t1 + NEIGHBOUR_SEC];
    return {
      ref: p, kind: kinds[i], target: k >= 0 ? mean(k) : 0, blank: mean(-1), peak, rival, rivalP,
      traj: pts.map((t) => (k >= 0 ? probAt(post, k, t) : 0)),
    };
  });
}

export interface SegSummary {
  n: number;
  target: number;
  blank: number;
  peak: number;
  heard: number; // share of segments whose peak passes 0.5
  traj: number[];
  rivals: [string, number][]; // most frequent top rivals, with counts
}

/** Means over a group of segments. */
export function summarize(segs: SegStat[]): SegSummary {
  const n = segs.length;
  const m = (f: (s: SegStat) => number) => (n ? segs.reduce((a, s) => a + f(s), 0) / n : 0);
  const rivals = new Map<string, number>();
  for (const s of segs) rivals.set(s.rival, (rivals.get(s.rival) ?? 0) + 1);
  return {
    n, target: m((s) => s.target), blank: m((s) => s.blank), peak: m((s) => s.peak), heard: m((s) => (s.peak > 0.5 ? 1 : 0)),
    traj: TRAJ_LABELS.map((_, j) => m((s) => s.traj[j])),
    rivals: [...rivals.entries()].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1)).slice(0, 3),
  };
}
