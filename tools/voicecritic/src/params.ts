// params.ts -- the tuner's parameters (#440): every key of assets/config/speech_formants.ini and the
// prosody knobs of assets/config/speech.ini, with the bounds the search may move them in, the grid it
// rounds to and the phonemes each one acts on. The bounds are declared here and nowhere else.
// Pure functions; tune.ts reads the shipped files and writes the candidates.
import { parseIni } from "./corpus.ts";

export type IniName = "formants" | "prosody";

export interface Param {
  key: string;
  file: IniName;
  shipped: number;
  lo: number;
  hi: number;
  step: number; // the grid values are rounded to (and the smallest move)
  phones: string[]; // the phonemes it acts on; [] for a global parameter
}

export const VOWELS = ["AA", "AE", "AH", "AO", "AW", "AY", "EH", "ER", "EY", "IH", "IY", "OW", "OY", "UH", "UW"];
const SONORANTS = ["L", "M", "N", "NG", "R", "W", "Y"];
const NASALS = ["M", "N", "NG"];
const LIQUIDS = ["L", "R", "W", "Y"];
const VOICED_FRIC = ["DH", "V", "Z", "ZH"];
const VOICED_STOPS = ["B", "D", "G"];
const VOICELESS_FRIC = ["F", "TH", "S", "SH", "HH"];
const VOICELESS_STOPS = ["P", "T", "K"];
const AFFRICATES = ["CH", "JH"];

/**
 * How far each formants key may move from its shipped value. rel: +-fraction of the shipped value;
 * add: +- an absolute amount ([down, up] or one number); abs: hard limits (formants: the range a
 * male voice's F1 / F2 / F3 plausibly spans). The bounds are the intersection, widened to hold the
 * shipped value. The first rule whose pattern matches wins; a key no rule matches is an error, so a
 * new key in the ini has to be given bounds here. fixed: never moved.
 */
interface Rule {
  re: RegExp;
  fixed?: boolean;
  rel?: number;
  add?: number | [number, number];
  abs?: [number, number];
  step?: number;
}

export const RULES: Rule[] = [
  // The recognizer normalises the level, so the output level would only move clipping.
  { re: /^level\.output$/, fixed: true },
  { re: /\.f1$/, rel: 0.25, abs: [150, 1000], step: 5 },
  { re: /\.f2$/, rel: 0.25, abs: [500, 2900], step: 10 },
  // R and ER: a rhotic F3 is about 1350-1600 Hz heard, and the tables play 1.0884 times their Hz (#472).
  { re: /^(R|ER)\.f3$/, rel: 0.3, abs: [1100, 3600], step: 10 },
  { re: /\.f3$/, rel: 0.2, abs: [1400, 3600], step: 10 },
  { re: /^table\.(q1|q2|q3|f4_q)$|^L\.notch_q$/, rel: 0.5, step: 0.5 },
  { re: /^table\.(f3_weight|f4_level)$|^L\.notch_depth$/, rel: 0.5, step: 0.01 },
  { re: /^table\.f4$/, rel: 0.2, step: 10 },
  { re: /^L\.notch$/, rel: 0.25, step: 10 },
  { re: /^dur\./, rel: 0.3, step: 1 },
  { re: /^release\./, add: 0.15, abs: [0.1, 0.9], step: 0.01 },
  { re: /^(fade|glide)$/, rel: 0.5, step: 1 },
  { re: /^burst(_voiced)?$/, rel: 0.6, step: 1 },
  { re: /^gain\./, rel: 0.4, step: 0.01 },
  { re: /^nasal_lowpass$/, rel: 0.5, step: 0.0005 },
  { re: /\.noise_fc$/, rel: 0.3, step: 10 },
  { re: /\.noise_bw$/, rel: 0.5, step: 10 },
  { re: /\.hp$/, add: [0.2, 0.1], abs: [0.3, 0.99], step: 0.001 },
  { re: /^level\.burst_decay$/, rel: 0.6, abs: [0, 1], step: 0.01 },
  { re: /^level\./, rel: 0.6, step: 0.01 },
];

/**
 * The prosody knobs as SPK_PkDefine registers them in src/audio/speech.bas: key, min, max, step
 * (test/tune.test.ts checks the two agree). The six feature_* switches are left alone: all on is
 * the shipped voice, and turning one off is a design decision, not a tuning step.
 */
export const PROSODY_KNOBS: [string, number, number, number][] = [
  ["step_semitones", 0.25, 4, 0.25],
  ["declination_per_word", 0, 1.5, 0.05],
  ["accent_semitones", 0, 6, 0.5],
  ["accents_per_phrase", 0, 4, 1],
  ["final_fall_semitones", 0, 8, 0.5],
  ["rise_semitones", 0, 6, 0.5],
  ["stress_pitch_spread", 0, 1, 0.1],
  ["glide_pitch", 0, 1, 1],
  ["liquid_glide", 1, 3, 0.25],
  ["stress_loudness_db", 0, 6, 0.5],
];

/** The phonemes a formants key acts on ([] = every sound, a global parameter). */
export function phonesFor(key: string): string[] {
  const m = /^([A-Z]+)\.(f[123]|noise_fc|noise_bw|hp|notch|notch_q|notch_depth)$/.exec(key);
  if (m) return [m[1]];
  const fixed: Record<string, string[]> = {
    "dur.vowel.unstressed": VOWELS, "dur.vowel.primary": VOWELS, "dur.vowel.secondary": VOWELS,
    "dur.sonorant": SONORANTS, "dur.voiced_fricative": VOICED_FRIC, "dur.voiced_stop": VOICED_STOPS,
    "dur.voiceless_fricative": VOICELESS_FRIC, "dur.voiceless_stop": VOICELESS_STOPS, "dur.affricate": AFFRICATES,
    "release.voiceless_stop": VOICELESS_STOPS, "release.voiced_stop": VOICED_STOPS, "release.affricate": AFFRICATES,
    burst: VOICELESS_STOPS, burst_voiced: VOICED_STOPS,
    "gain.nasal": NASALS, "gain.liquid": LIQUIDS, "gain.voiced_stop": VOICED_STOPS, nasal_lowpass: NASALS,
    "level.voiced_fric_buzz": VOICED_FRIC, "level.voiced_fric_noise": ["DH", "V"], "level.z_noise": ["Z", "ZH"],
    "level.fric_noise": ["F", "TH", "HH"], "level.s_noise": ["S"], "level.sh_noise": ["SH"],
    "level.voice_bar": VOICED_STOPS, "level.voiced_burst": VOICED_STOPS,
    "level.burst": VOICELESS_STOPS, "level.burst_decay": VOICELESS_STOPS,
    "level.aspiration": VOICELESS_STOPS, "level.aspiration_decay": VOICELESS_STOPS,
    "level.affricate_noise": AFFRICATES, "level.affricate_onset": AFFRICATES, "level.jh_voicing": ["JH"],
  };
  return fixed[key] ?? [];
}

const decimals = (step: number) => {
  const s = String(step);
  return s.includes(".") ? s.length - s.indexOf(".") - 1 : 0;
};

/** Rounded to the parameter's grid and clamped into its bounds (a grid point inside them). */
export function clampQuantize(p: Param, v: number): number {
  const c = Math.min(p.hi, Math.max(p.lo, v));
  let q = Math.round(c / p.step) * p.step;
  if (q > p.hi + 1e-9) q -= p.step;
  if (q < p.lo - 1e-9) q += p.step;
  return Number(q.toFixed(decimals(p.step)));
}

/** A value as the ini holds it: plain decimal, no exponent, no trailing zeros. */
export function formatValue(p: Param, v: number): string {
  const s = v.toFixed(Math.max(decimals(p.step), decimals(p.shipped)));
  return s.includes(".") ? s.replace(/0+$/, "").replace(/\.$/, "") : s;
}

function boundsFromRule(r: Rule, s: number): [number, number] {
  let lo = -Infinity, hi = Infinity;
  if (r.rel !== undefined) { lo = s - Math.abs(s) * r.rel; hi = s + Math.abs(s) * r.rel; }
  if (r.add !== undefined) {
    const [d, u] = typeof r.add === "number" ? [r.add, r.add] : r.add;
    lo = Math.max(lo, s - d);
    hi = Math.min(hi, s + u);
  }
  if (r.abs) { lo = Math.max(lo, r.abs[0]); hi = Math.min(hi, r.abs[1]); }
  return [Math.min(lo, s), Math.max(hi, s)];
}

/** The tunable parameters: every formants key a rule does not fix, then the prosody knobs. */
export function buildParams(formantsIni: string, prosodyIni: string): Param[] {
  const out: Param[] = [];
  for (const [key, txt] of parseIni(formantsIni)) {
    const rule = RULES.find((r) => r.re.test(key));
    if (!rule) throw new Error(`params.ts: no bounds rule for speech_formants.ini key ${key}`);
    if (rule.fixed) continue;
    const s = Number(txt);
    const [lo, hi] = boundsFromRule(rule, s);
    out.push({ key, file: "formants", shipped: s, lo, hi, step: rule.step ?? 0.01, phones: phonesFor(key) });
  }
  const pro = parseIni(prosodyIni);
  for (const [key, lo, hi, step] of PROSODY_KNOBS) {
    const txt = pro.get(key);
    if (txt === undefined) throw new Error(`params.ts: speech.ini has no ${key}`);
    out.push({ key, file: "prosody", shipped: Number(txt), lo, hi, step, phones: [] });
  }
  return out;
}

export type Values = Record<string, number>;

export const shippedValues = (params: Param[]): Values => Object.fromEntries(params.map((p) => [p.key, p.shipped]));

/** Each parameter's move from its shipped value over half its bounds' width, squared and summed. */
export function drift(params: Param[], v: Values): number {
  let d = 0;
  for (const p of params) {
    const hw = (p.hi - p.lo) / 2;
    if (hw > 0) d += ((v[p.key] - p.shipped) / hw) ** 2;
  }
  return d;
}

/** F1 < F2 < F3 by at least 100 Hz for every voiced phoneme, as in every shipped table. */
export function valid(v: Values): boolean {
  for (const k of Object.keys(v)) {
    const m = /^([A-Z]+)\.f1$/.exec(k);
    if (!m) continue;
    const f1 = v[k], f2 = v[`${m[1]}.f2`], f3 = v[`${m[1]}.f3`];
    if (f2 !== undefined && f1 + 100 > f2) return false;
    if (f2 !== undefined && f3 !== undefined && f2 + 100 > f3) return false;
  }
  return true;
}

/** The shipped ini text with the given values written in place; comments and order kept. */
export function writeIni(shippedText: string, params: Param[], v: Values, file: IniName, header: string): string {
  const byKey = new Map(params.filter((p) => p.file === file).map((p) => [p.key, p]));
  const lines = shippedText.split("\n").map((raw) => {
    const cr = raw.endsWith("\r") ? "\r" : "";
    const l = cr ? raw.slice(0, -1) : raw;
    const e = l.indexOf("=");
    if (l.trimStart().startsWith(";") || e <= 0) return raw;
    const p = byKey.get(l.slice(0, e).trim());
    return p ? `${p.key}=${formatValue(p, v[p.key])}${cr}` : raw;
  });
  return header + lines.join("\n");
}

/** Parameters whose value differs from shipped. */
export const changed = (params: Param[], v: Values): Param[] => params.filter((p) => v[p.key] !== p.shipped);
