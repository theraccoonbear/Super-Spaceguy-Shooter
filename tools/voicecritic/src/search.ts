// search.ts -- the tuner's search (#440): a seeded RNG, the error statistics that guide it, the
// proposals (which parameters to move and by how much), the targeted subset a proposal is first
// tried on, and the objective and acceptance rule. Pure functions over plain data, so a run is
// repeatable and a checkpoint (tune-state.ts) resumes it exactly.
import { clampQuantize, drift, type Param, valid, type Values } from "./params.ts";
import { align, stripStress } from "./per.ts";

/** mulberry32: a 32-bit state, so a checkpoint stores the generator as one number. */
export class Rng {
  state: number;
  constructor(seed: number) {
    this.state = seed >>> 0;
  }
  next(): number {
    let t = (this.state = (this.state + 0x6d2b79f5) >>> 0);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }
  int(n: number): number {
    return Math.floor(this.next() * n);
  }
  /** Standard normal (Box-Muller; two draws per call, none cached). */
  normal(): number {
    const u = 1 - this.next();
    const v = this.next();
    return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v);
  }
  /** An index drawn with probability proportional to its weight. */
  weighted(w: number[]): number {
    const sum = w.reduce((a, b) => a + b, 0);
    let x = this.next() * sum;
    for (let i = 0; i < w.length; i++) if ((x -= w[i]) < 0) return i;
    return w.length - 1;
  }
}

/** A corpus line the tuner scores: its id, set and the phonemes the synth queued for it. */
export interface TuneLine {
  id: string;
  set: "train" | "phonemes" | "holdout";
  expected: string[];
}

export interface Config {
  seed: number;
  lambda: number; // weight of the drift penalty, in PER units per unit of drift
  phonemeWeight: number; // weight of the phoneme set's phonemes next to train's
  subsetLines: number; // lines a proposal is first tried on
  holdoutEvery: number; // score the holdout after this many accepted steps
  plateau: number; // stop after this many proposals in a row are rejected
  step: number; // a move's standard deviation, as a fraction of half the bounds' width
}

export const DEFAULT_CONFIG: Config = {
  seed: 440, lambda: 0.005, phonemeWeight: 0.5, subsetLines: 8, holdoutEvery: 5, plateau: 120, step: 0.35,
};

export const lineWeight = (cfg: Config, l: TuneLine) => (l.set === "phonemes" ? cfg.phonemeWeight : 1);

/** Errors (stress stripped) of one line's recognized phonemes. */
export function lineErrors(l: TuneLine, recognized: string): number {
  return align(stripStress(l.expected), stripStress(recognized === "" ? [] : recognized.split(" "))).distance;
}

export interface Tally {
  err: number; // weighted errors
  n: number; // weighted phonemes
}

export function tally(cfg: Config, lines: TuneLine[], rec: Record<string, string>): Tally {
  let err = 0, n = 0;
  for (const l of lines) {
    const w = lineWeight(cfg, l);
    err += w * lineErrors(l, rec[l.id] ?? "");
    n += w * l.expected.length;
  }
  return { err, n };
}

/** The objective: weighted pooled PER of train and the phoneme set plus lambda times the drift. */
export function objective(cfg: Config, t: Tally, driftValue: number): number {
  return t.err / t.n + cfg.lambda * driftValue;
}

/** Strictly lower is better; the recognizer and renderer are deterministic, so there is no noise margin. */
export const accept = (candidate: number, current: number) => candidate < current - 1e-12;

/**
 * The targeted gate: would the full objective improve if the lines outside the subset stayed as
 * they are? Subset errors are weighted; nFull is the weighted phoneme count of the full set.
 */
export function subsetPasses(cfg: Config, candErr: number, curErr: number, nFull: number, candDrift: number, curDrift: number): boolean {
  return accept(candErr / nFull + cfg.lambda * candDrift, curErr / nFull + cfg.lambda * curDrift);
}

export interface Stats {
  phoneErr: [string, number][]; // weighted errors per expected phoneme, worst first
  confusions: [string, string, number][]; // weighted substitutions ref -> hyp, most first
}

export function errorStats(cfg: Config, lines: TuneLine[], rec: Record<string, string>): Stats {
  const pe = new Map<string, number>();
  const cf = new Map<string, number>();
  for (const l of lines) {
    const w = lineWeight(cfg, l);
    const r = rec[l.id] ?? "";
    for (const op of align(stripStress(l.expected), stripStress(r === "" ? [] : r.split(" "))).ops) {
      if (op.op === "sub" || op.op === "del") pe.set(op.ref, (pe.get(op.ref) ?? 0) + w);
      if (op.op === "sub") cf.set(`${op.ref} ${op.hyp}`, (cf.get(`${op.ref} ${op.hyp}`) ?? 0) + w);
    }
  }
  return {
    phoneErr: [...pe.entries()].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1)),
    confusions: [...cf.entries()]
      .map(([k, n]): [string, string, number] => [k.split(" ")[0], k.split(" ")[1], n])
      .sort((a, b) => b[2] - a[2] || (`${a[0]} ${a[1]}` < `${b[0]} ${b[1]}` ? -1 : 1)),
  };
}

export interface Change {
  key: string;
  from: number;
  to: number;
}

export interface Proposal {
  kind: "phone" | "confusion" | "global" | "repeat";
  target: string; // what it aims at, for the log: a phoneme, "N->M", "global" or the repeated step
  phones: string[]; // the phonemes whose lines make up the subset ([] = a spread of lines)
  changes: Change[];
}

/** The search's own state that a checkpoint keeps besides the values. */
export interface SearchState {
  rng: number;
  scale: Record<string, number>; // per-parameter step multiplier: grows on success, shrinks on failure
  lastAccepted: Change[] | null; // repeated once more in the same direction after an acceptance
}

const TOP = 10;

/** Move k distinct parameters from pool by a normal step each; null if no valid move was found. */
function perturb(cfg: Config, rng: Rng, pool: Param[], v: Values, scale: Record<string, number>): Change[] | null {
  for (let attempt = 0; attempt < 10; attempt++) {
    const r = rng.next();
    const k = Math.min(pool.length, r < 0.5 ? 1 : r < 0.85 ? 2 : 3);
    const picked: Param[] = [];
    const left = [...pool];
    for (let i = 0; i < k; i++) picked.push(left.splice(rng.int(left.length), 1)[0]);
    const changes: Change[] = [];
    for (const p of picked) {
      const from = v[p.key];
      const hw = (p.hi - p.lo) / 2;
      const d = rng.normal() * cfg.step * hw * (scale[p.key] ?? 1);
      let to = clampQuantize(p, from + d);
      if (to === from) to = clampQuantize(p, from + (d >= 0 ? p.step : -p.step));
      if (to === from) to = clampQuantize(p, from + (d >= 0 ? -p.step : p.step));
      if (to !== from) changes.push({ key: p.key, from, to });
    }
    if (changes.length === 0) continue;
    if (valid(applyChanges(v, changes))) return changes;
  }
  return null;
}

export function applyChanges(v: Values, changes: Change[]): Values {
  const out = { ...v };
  for (const c of changes) out[c.key] = c.to;
  return out;
}

/**
 * The next proposal. After an acceptance the same step is tried once more (pattern search). Else,
 * confusion-guided: 15% a global parameter (wavetable shape, timing, prosody), 30% the parameters of
 * both phonemes of one of the top confusions, 55% one of the phonemes with the most errors; the
 * phoneme or confusion is drawn with probability proportional to its error count.
 */
export function propose(cfg: Config, params: Param[], v: Values, stats: Stats, s: SearchState): Proposal {
  const rng = new Rng(s.rng);
  try {
    if (s.lastAccepted) {
      const byKey = new Map(params.map((p) => [p.key, p]));
      const changes = s.lastAccepted
        .map((c) => ({ key: c.key, from: v[c.key], to: clampQuantize(byKey.get(c.key)!, v[c.key] + (c.to - c.from)) }))
        .filter((c) => c.to !== c.from);
      s.lastAccepted = null;
      if (changes.length > 0 && valid(applyChanges(v, changes))) {
        const phones = [...new Set(changes.flatMap((c) => byKey.get(c.key)!.phones))];
        return { kind: "repeat", target: changes.map((c) => c.key).join(" "), phones, changes };
      }
    }
    for (let tries = 0; tries < 20; tries++) {
      const r = rng.next();
      let kind: Proposal["kind"], target: string, phones: string[], pool: Param[];
      if (r < 0.15 || stats.phoneErr.length === 0) {
        kind = "global"; target = "global"; phones = [];
        pool = params.filter((p) => p.phones.length === 0);
      } else if (r < 0.45 && stats.confusions.length > 0) {
        const top = stats.confusions.slice(0, TOP);
        const [a, b] = top[rng.weighted(top.map((c) => c[2]))];
        kind = "confusion"; target = `${a}->${b}`; phones = [a, b];
        pool = params.filter((p) => p.phones.includes(a) || p.phones.includes(b));
      } else {
        const top = stats.phoneErr.slice(0, TOP);
        const ph = top[rng.weighted(top.map((c) => c[1]))][0];
        kind = "phone"; target = ph; phones = [ph];
        pool = params.filter((p) => p.phones.includes(ph));
      }
      if (pool.length === 0) continue;
      const changes = perturb(cfg, rng, pool, v, s.scale);
      if (changes) return { kind, target, phones, changes };
    }
    throw new Error("search.ts: no valid proposal in 20 tries");
  } finally {
    s.rng = rng.state;
  }
}

/** Update the step multipliers after a proposal was accepted or rejected. */
export function adapt(s: SearchState, p: Proposal, accepted: boolean): void {
  for (const c of p.changes) {
    const x = (s.scale[c.key] ?? 1) * (accepted ? 1.3 : 0.92);
    s.scale[c.key] = Math.min(3, Math.max(0.15, x));
  }
  if (accepted) s.lastAccepted = p.changes;
}

/**
 * The lines a proposal is first tried on: the ones with the most of its phonemes (ties by id), or
 * for a global proposal a draw spread over the train and phoneme sets.
 */
export function subsetFor(lines: TuneLine[], phones: string[], max: number, rngState: number): { ids: string[]; rng: number } {
  if (phones.length === 0) {
    const rng = new Rng(rngState);
    const left = [...lines];
    const ids: string[] = [];
    while (ids.length < max && left.length > 0) ids.push(left.splice(rng.int(left.length), 1)[0].id);
    return { ids: ids.sort(), rng: rng.state };
  }
  const want = new Set(phones);
  const scored = lines
    .map((l) => [l.id, stripStress(l.expected).filter((p) => want.has(p)).length] as [string, number])
    .filter(([, n]) => n > 0)
    .sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1));
  return { ids: scored.slice(0, max).map(([id]) => id).sort(), rng: rngState };
}
