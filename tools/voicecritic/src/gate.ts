// gate.ts -- the phase 1 measurement (#440): recognize the WAVs builds/voicerender wrote and
// score them against the phonemes the synth queued. Prints a markdown table, the mean phoneme
// error rate (with and without stress digits), the most frequent confusions and timings, and
// writes <dir>/results.json. The seed of the later scorer.
// Usage (through tools/dev): tools/dev critic gate [lines] [outdir]
import { readFileSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { performance } from "node:perf_hooks";
import { loadPcm16k, MODEL_RATE } from "./audio.ts";
import { loadRecognizer, recognizePcm } from "./model.ts";
import { align, stripStress } from "./per.ts";

const dir = process.argv[2];
if (!dir) {
  console.error("usage: gate.ts <dir with manifest.tsv>");
  process.exit(1);
}
const rows = readFileSync(join(dir, "manifest.tsv"), "utf8")
  .split("\n")
  .slice(1)
  .filter((l) => l.trim() !== "")
  .map((l) => {
    const [wav, text, phonemes] = l.split("\t");
    return { wav, text, expected: phonemes.trim().split(/\s+/) };
  });

const t0 = performance.now();
const r = await loadRecognizer();
const loadMs = performance.now() - t0;
console.log(`model: input ${r.inputName}, output ${r.outputName}, vocab ${r.vocab.length}, blank ${r.blankId} (${r.vocab[r.blankId]})`);
console.log(`model load: ${loadMs.toFixed(0)} ms`);

const confusions = new Map<string, number>();
const bump = (k: string) => confusions.set(k, (confusions.get(k) ?? 0) + 1);
const results = [];
let sumStress = 0;
let sumBare = 0;
let refTotal = 0;
let errStress = 0;
let errBare = 0;
let audioSecs = 0;
let recMs = 0;
for (const row of rows) {
  const pcm = loadPcm16k(join(dir, row.wav));
  const t = performance.now();
  const rec = await recognizePcm(r, pcm);
  const ms = performance.now() - t;
  const secs = pcm.length / MODEL_RATE;
  audioSecs += secs;
  recMs += ms;
  const s = align(row.expected, rec.phonemes);
  const b = align(stripStress(row.expected), stripStress(rec.phonemes));
  for (const op of b.ops) {
    if (op.op === "sub") bump(`${op.ref} -> ${op.hyp}`);
    else if (op.op === "del") bump(`${op.ref} -> (missed)`);
    else if (op.op === "ins") bump(`(extra) -> ${op.hyp}`);
  }
  const perS = s.distance / row.expected.length;
  const perB = b.distance / row.expected.length;
  sumStress += perS;
  sumBare += perB;
  refTotal += row.expected.length;
  errStress += s.distance;
  errBare += b.distance;
  results.push({
    wav: row.wav,
    text: row.text,
    expected: row.expected.join(" "),
    recognized: rec.phonemes.join(" "),
    tokens: rec.tokens.join(" "),
    perStress: perS,
    perBare: perB,
    seconds: secs,
    recognizeMs: ms,
    meanLogProb: rec.meanLogProb,
  });
}

const pct = (x: number) => `${(100 * x).toFixed(1)}%`;
console.log("");
console.log("| # | line | expected | recognized | PER | PER (no stress) | ms |");
console.log("|---|---|---|---|---|---|---|");
results.forEach((x, i) =>
  console.log(`| ${i + 1} | ${x.text} | ${x.expected} | ${x.recognized} | ${pct(x.perStress)} | ${pct(x.perBare)} | ${x.recognizeMs.toFixed(0)} |`),
);
console.log("");
console.log(`mean PER over lines: ${pct(sumStress / results.length)} with stress, ${pct(sumBare / results.length)} without`);
console.log(`pooled PER (errors / expected phonemes): ${pct(errStress / refTotal)} with stress (${errStress}/${refTotal}), ${pct(errBare / refTotal)} without (${errBare}/${refTotal})`);
console.log(`recognize: ${(recMs / results.length).toFixed(0)} ms per clip, ${audioSecs.toFixed(1)} s of audio in ${(recMs / 1000).toFixed(1)} s (${(audioSecs / (recMs / 1000)).toFixed(1)}x real time)`);
console.log("");
console.log("most frequent confusions (stress stripped):");
[...confusions.entries()]
  .sort((a, b) => b[1] - a[1])
  .slice(0, 20)
  .forEach(([k, n]) => console.log(`  ${String(n).padStart(3)}  ${k}`));

const out = join(dir, "results.json");
writeFileSync(out, JSON.stringify({ modelLoadMs: loadMs, model: statSync(join(process.env.VOICECRITIC_MODEL_DIR ?? "", "model.int8.onnx")).size, results }, null, 2));
console.log(`\nwrote ${out}`);
