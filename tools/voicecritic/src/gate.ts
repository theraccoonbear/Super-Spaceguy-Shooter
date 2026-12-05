// gate.ts -- score a rendered set (#440): recognize the WAVs builds/voicerender wrote and score them
// against the phonemes the synth queued. Prints the per-line table, pooled phoneme error rates (with
// and without stress digits), the most frequent confusions and the error rate per phoneme.
// Then the same for every reference present, each next to the synth on the same lines:
//   <dir>/ref/<voice>/<id>.wav               reference voices (tools/dev critic refs <dir>; generated)
//   tools/voicecritic/refs/human/<speaker>/<id>.wav   human recordings (gitignored; see README.md)
// Writes <dir>/results.json.
// Usage (through tools/dev): tools/dev critic score <dir> [--brief]
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { join } from "node:path";
import { performance } from "node:perf_hooks";
import { loadRecognizer } from "./model.ts";
import {
  addLine, emptyScore, pct, perBare, perStress, phoneRates, readManifest, scoreDir, toJson, topConfusions, wavDirs,
  type SetScore,
} from "./score.ts";

const args = process.argv.slice(2);
const brief = args.includes("--brief");
const dir = args.find((a) => !a.startsWith("--"));
if (!dir) {
  console.error("usage: gate.ts <dir with manifest.tsv> [--brief]");
  process.exit(1);
}
const humanDir = fileURLToPath(new URL("../refs/human/", import.meta.url));
const rows = readManifest(dir);

const t0 = performance.now();
const r = await loadRecognizer();
console.log(`model: input ${r.inputName}, output ${r.outputName}, vocab ${r.vocab.length}, blank ${r.blankId} (${r.vocab[r.blankId]}); load ${(performance.now() - t0).toFixed(0)} ms`);

const synth = await scoreDir(r, "synth", rows, dir);
if (!brief) {
  console.log("");
  console.log("| id | line | expected | recognized | PER | PER (no stress) |");
  console.log("|---|---|---|---|---|---|");
  for (const x of synth.lines) console.log(`| ${x.id} | ${x.text} | ${x.expected} | ${x.recognized} | ${pct(x.perStress)} | ${pct(x.perBare)} |`);
}
console.log("");
console.log(`synth: ${synth.lines.length} lines, ${synth.phonemes} phonemes; pooled PER ${pct(perBare(synth))} without stress (${synth.errBare}/${synth.phonemes}), ${pct(perStress(synth))} with stress (${synth.errStress}/${synth.phonemes})`);
console.log(`recognize: ${synth.audioSecs.toFixed(1)} s of audio in ${(synth.recMs / 1000).toFixed(1)} s`);
console.log("");
console.log("most frequent confusions (stress stripped):");
for (const [k, n] of topConfusions(synth, 20)) console.log(`  ${String(n).padStart(3)}  ${k}`);
console.log("");
console.log("error rate per expected phoneme (stress stripped; substitutions and misses), worst first:");
console.log("  " + phoneRates(synth).map(([p, n, e]) => `${p} ${pct(e)} (${n})`).join(", "));

// The synth's score on just the lines a reference has.
function sameLines(ref: SetScore): SetScore {
  const ids = new Set(ref.lines.map((l) => l.id));
  const s = emptyScore("synth");
  if (ids.size === synth.lines.length) return synth;
  for (const l of synth.lines) {
    if (!ids.has(l.id)) continue;
    const row = rows.find((x) => x.id === l.id)!;
    addLine(s, row, l.recognized === "" ? [] : l.recognized.split(" "));
  }
  return s;
}

const refs: SetScore[] = [];
for (const v of wavDirs(join(dir, "ref"))) refs.push(await scoreDir(r, `flite ${v}`, rows, join(dir, "ref", v)));
for (const h of wavDirs(humanDir)) refs.push(await scoreDir(r, `human ${h}`, rows, join(humanDir, h)));
const refOut = [];
if (refs.length > 0) {
  console.log("");
  console.log("| voice | lines | phonemes | PER (no stress) | PER (stressed) | synth on the same lines (no stress) |");
  console.log("|---|---|---|---|---|---|");
  for (const s of refs) {
    if (s.lines.length === 0) continue;
    const syn = sameLines(s);
    console.log(`| ${s.name} | ${s.lines.length} | ${s.phonemes} | ${pct(perBare(s))} | ${pct(perStress(s))} | ${pct(perBare(syn))} |`);
    refOut.push({ ...toJson(s), synthSameLinesPerBare: perBare(syn) });
    if (!brief) console.log(`|   top confusions | ${topConfusions(s, 6).map(([k, n]) => `${k} ${n}`).join("; ")} | | | | |`);
  }
}

const out = join(dir, "results.json");
writeFileSync(out, JSON.stringify({ synth: toJson(synth), references: refOut }, null, 2));
console.log(`\nwrote ${out}`);
