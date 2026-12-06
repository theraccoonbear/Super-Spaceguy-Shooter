// score.ts -- phoneme error rates for a set of clips (#440): pooled PER with and without stress
// digits, confusion counts, and the error rate per expected phoneme. Shared by gate.ts for the
// synth, the reference voices and human recordings.
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { performance } from "node:perf_hooks";
import { loadPcm16k, MODEL_RATE } from "./audio.ts";
import { type Recognizer, recognizePcm } from "./model.ts";
import { align, stripStress } from "./per.ts";

export interface Row {
  id: string; // the WAV name without .wav: the corpus line id
  wav: string;
  text: string; // what the synth was given (text, or /ARPAbet)
  say: string; // text a reference voice or a person reads; "" when there is none (nonsense, or "-": a made-up name)
  expected: string[];
  // voicerender --timings: [start, end) in samples at the WAV's rate, one per expected phoneme (#447)
  timings?: [number, number][];
}

/** manifest.tsv from tools/voicerender.bas: wav, text, phonemes[, say[, timings]]. */
export function readManifest(dir: string): Row[] {
  return readFileSync(join(dir, "manifest.tsv"), "utf8")
    .split("\n")
    .slice(1)
    .filter((l) => l.trim() !== "")
    .map((l) => {
      const [wav, text, phonemes, say, timings] = l.split("\t");
      const s = (say ?? "").trim();
      const sayText = s === "-" ? "" : s !== "" ? s : text.startsWith("/") ? "" : text;
      const expected = phonemes.trim().split(/\s+/);
      const row: Row = { id: wav.replace(/\.wav$/, ""), wav, text, say: sayText, expected };
      if (timings !== undefined && timings.trim() !== "") {
        row.timings = timings.trim().split(/\s+/).map((t): [number, number] => {
          const [a, b] = t.split(":").map(Number);
          return [a, b];
        });
        if (row.timings.length !== expected.length) throw new Error(`${wav}: ${row.timings.length} timings for ${expected.length} phonemes`);
      }
      return row;
    });
}

export interface LineScore {
  id: string;
  text: string;
  expected: string;
  recognized: string;
  perStress: number;
  perBare: number;
  seconds: number;
  recognizeMs: number;
}

export interface SetScore {
  name: string;
  lines: LineScore[];
  phonemes: number;
  errStress: number;
  errBare: number;
  confusions: Map<string, number>;
  perPhone: Map<string, { n: number; err: number }>;
  audioSecs: number;
  recMs: number;
}

export function emptyScore(name: string): SetScore {
  return { name, lines: [], phonemes: 0, errStress: 0, errBare: 0, confusions: new Map(), perPhone: new Map(), audioSecs: 0, recMs: 0 };
}

/** Add one clip's recognized phonemes to a set's totals. */
export function addLine(s: SetScore, row: Row, recognized: string[], seconds = 0, ms = 0): void {
  const st = align(row.expected, recognized);
  const b = align(stripStress(row.expected), stripStress(recognized));
  const bump = (k: string) => s.confusions.set(k, (s.confusions.get(k) ?? 0) + 1);
  const ph = (p: string) => {
    let e = s.perPhone.get(p);
    if (!e) s.perPhone.set(p, (e = { n: 0, err: 0 }));
    return e;
  };
  for (const op of b.ops) {
    if (op.op === "eq") ph(op.ref).n++;
    else if (op.op === "sub") { bump(`${op.ref} -> ${op.hyp}`); const e = ph(op.ref); e.n++; e.err++; }
    else if (op.op === "del") { bump(`${op.ref} -> (missed)`); const e = ph(op.ref); e.n++; e.err++; }
    else bump(`(extra) -> ${op.hyp}`);
  }
  s.phonemes += row.expected.length;
  s.errStress += st.distance;
  s.errBare += b.distance;
  s.audioSecs += seconds;
  s.recMs += ms;
  s.lines.push({
    id: row.id, text: row.text, expected: row.expected.join(" "), recognized: recognized.join(" "),
    perStress: st.distance / row.expected.length, perBare: b.distance / row.expected.length, seconds, recognizeMs: ms,
  });
}

/** Recognize each row's WAV in wavDir (<id>.wav) and score it; rows without a WAV there are skipped. */
export async function scoreDir(r: Recognizer, name: string, rows: Row[], wavDir: string): Promise<SetScore> {
  const s = emptyScore(name);
  for (const row of rows) {
    const path = join(wavDir, `${row.id}.wav`);
    if (!existsSync(path)) continue;
    const pcm = loadPcm16k(path);
    const t = performance.now();
    const rec = await recognizePcm(r, pcm);
    addLine(s, row, rec.phonemes, pcm.length / MODEL_RATE, performance.now() - t);
  }
  return s;
}

/** Directories under dir that hold WAVs (one per reference voice or speaker). */
export function wavDirs(dir: string): string[] {
  if (!existsSync(dir)) return [];
  return readdirSync(dir, { withFileTypes: true })
    .filter((d) => d.isDirectory() && readdirSync(join(dir, d.name)).some((f) => f.endsWith(".wav")))
    .map((d) => d.name)
    .sort();
}

export const pct = (x: number) => `${(100 * x).toFixed(1)}%`;
export const perBare = (s: SetScore) => (s.phonemes ? s.errBare / s.phonemes : 0);
export const perStress = (s: SetScore) => (s.phonemes ? s.errStress / s.phonemes : 0);

export function topConfusions(s: SetScore, n: number): [string, number][] {
  return [...s.confusions.entries()].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1)).slice(0, n);
}

/** Per expected phoneme: [phoneme, count, error rate], worst first. */
export function phoneRates(s: SetScore): [string, number, number][] {
  return [...s.perPhone.entries()]
    .map(([p, e]): [string, number, number] => [p, e.n, e.err / e.n])
    .sort((a, b) => b[2] - a[2] || b[1] - a[1] || (a[0] < b[0] ? -1 : 1));
}

export function toJson(s: SetScore) {
  return {
    name: s.name, lines: s.lines.length, phonemes: s.phonemes, perBare: perBare(s), perStress: perStress(s),
    confusions: topConfusions(s, 40), perPhone: phoneRates(s), results: s.lines,
  };
}
