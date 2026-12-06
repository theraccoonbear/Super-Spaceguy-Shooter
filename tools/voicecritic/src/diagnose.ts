// diagnose.ts -- where the recognizer loses the synth (#447). For an evaluation directory holding
// rendered sets (<dir>/<set>/manifest.tsv with voicerender --timings, as `tools/dev critic eval`
// writes them), recognize every clip once and break the errors down (breakdown.ts): by phoneme class,
// substitution vs deletion, by neighbour, and the recognizer's posteriors over each phoneme's known
// samples. A set with <set>/ref/rms/ (the standing reference voice) gets the same error breakdown for
// rms, next to the synth on the same lines. Writes <dir>/diagnosis.md and <dir>/summary.json (what
// compare.ts reads).
// Usage (through tools/dev): tools/dev critic diagnose <dir>
import { existsSync, openSync, readSync, closeSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { loadPcm16k } from "./audio.ts";
import {
  Breakdown, CLASS_NAMES, CTXS, TRAJ_LABELS, bareMap, errRate, framePosteriors, outcomes, phoneClass, segmentStats,
  summarize, topSubs, type SegStat, type Tally,
} from "./breakdown.ts";
import { decodeLogits, loadRecognizer, logitsPcm, recognizePcm } from "./model.ts";
import { stripStress } from "./per.ts";
// reference.ts runs as a script on import, so its REFERENCE_VOICE is repeated here
const REFERENCE_VOICE = "rms";
import { readManifest } from "./score.ts";

const dir = process.argv[2];
if (!dir) {
  console.error("usage: diagnose.ts <dir with <set>/manifest.tsv>");
  process.exit(1);
}

/** A WAV's sample rate (the fmt chunk right after the RIFF header, as voicerender writes it). */
function wavRate(path: string): number {
  const fd = openSync(path, "r");
  const b = Buffer.alloc(28);
  readSync(fd, b, 0, 28, 0);
  closeSync(fd);
  if (b.toString("ascii", 12, 16) !== "fmt ") throw new Error(`${path}: no fmt chunk at 12`);
  return b.readUInt32LE(24);
}

const sets = readdirSync(dir, { withFileTypes: true })
  .filter((d) => d.isDirectory() && existsSync(join(dir, d.name, "manifest.tsv")))
  .map((d) => d.name)
  .sort((a, b) => ["train", "holdout", "phonemes"].indexOf(a) - ["train", "holdout", "phonemes"].indexOf(b) || (a < b ? -1 : 1));
if (sets.length === 0) throw new Error(`${dir}: no <set>/manifest.tsv`);

const r = await loadRecognizer();
const map = bareMap(r.vocab);

interface SetResult {
  name: string;
  synth: Breakdown;
  synthSame: Breakdown; // the synth on the lines the reference has
  ref?: Breakdown;
  segs: SegStat[];
}

const results: SetResult[] = [];
for (const set of sets) {
  const sdir = join(dir, set);
  const rows = readManifest(sdir);
  const refDir = join(sdir, "ref", REFERENCE_VOICE);
  const res: SetResult = { name: set, synth: new Breakdown(), synthSame: new Breakdown(), segs: [] };
  if (existsSync(refDir)) res.ref = new Breakdown();
  for (const row of rows) {
    const wav = join(sdir, row.wav);
    const lg = await logitsPcm(r, loadPcm16k(wav));
    const rec = decodeLogits(r, lg);
    const oc = outcomes(row.expected, rec.phonemes, row.timings);
    res.synth.add(oc);
    if (row.timings) {
      const rate = wavRate(wav);
      const post = framePosteriors(lg.data, lg.frames, lg.vocabSize, map, r.blankId);
      res.segs.push(...segmentStats(post, map, stripStress(row.expected), row.timings.map(([a, b]): [number, number] => [a / rate, b / rate]), oc.outcomes.map((o) => o.kind)));
    }
    const refWav = join(refDir, `${row.id}.wav`);
    if (res.ref && existsSync(refWav)) {
      res.synthSame.add(oc);
      res.ref.add(outcomes(row.expected, (await recognizePcm(r, loadPcm16k(refWav))).phonemes));
    }
  }
  results.push(res);
  console.log(`${set}: ${res.synth.lines} lines, ${res.synth.n} phonemes, PER ${pct(res.synth.per())}` + (res.ref ? `; ${REFERENCE_VOICE} ${pct(res.ref.per())} on ${res.ref.lines} lines (synth ${pct(res.synthSame.per())} there)` : ""));
}

function pct(x: number): string {
  return `${(100 * x).toFixed(1)}%`;
}

function merge(pick: (s: SetResult) => Breakdown | undefined): Breakdown {
  const b = new Breakdown();
  for (const s of results) {
    const x = pick(s);
    if (!x) continue;
    b.n += x.n; b.ins += x.ins; b.lines += x.lines;
    const add = (t: Tally, u: Tally) => { t.n += u.n; t.sub += u.sub; t.del += u.del; for (const [k, v] of u.subs) t.subs.set(k, (t.subs.get(k) ?? 0) + v); };
    const sub = <K>(m: Map<K, Tally>, k: K) => { let t = m.get(k); if (!t) m.set(k, (t = { n: 0, sub: 0, del: 0, subs: new Map() })); return t; };
    add(b.all, x.all);
    for (const [k, t] of x.byPhone) add(sub(b.byPhone, k), t);
    for (const [k, t] of x.byClass) add(sub(b.byClass, k), t);
    for (const [m0, m1] of [[b.byClassPrev, x.byClassPrev], [b.byClassNext, x.byClassNext]] as const) {
      for (const [c, cm] of m1) {
        let bm = m0.get(c);
        if (!bm) m0.set(c, (bm = new Map()));
        for (const [ctx, t] of cm) add(sub(bm, ctx), t);
      }
    }
    for (const [k, v] of x.insertions) b.insertions.set(k, (b.insertions.get(k) ?? 0) + v);
  }
  return b;
}

const all = merge((s) => s.synth);
const allSame = merge((s) => (s.ref ? s.synthSame : undefined));
const allRef = results.some((s) => s.ref) ? merge((s) => s.ref) : undefined;
const allSegs = results.flatMap((s) => s.segs);

const cell = (t: Tally | undefined) => (t && t.n ? `${pct(errRate(t))} (${t.n})` : "-");
const subsTxt = (t: Tally | undefined, k = 4) => (t ? topSubs(t, k).map(([h, n]) => `${h} ${n}`).join(", ") : "");
const out: string[] = [];
out.push(`# Diagnosis: ${dir}`, "");
out.push("Error rates are stress-stripped. A class or phoneme rate counts substitutions and deletions of the expected phoneme over its count (insertions cannot be attributed to one); the pooled PER also counts insertions.", "");
out.push("## Pooled", "");
out.push(`| set | lines | phonemes | synth PER | ${REFERENCE_VOICE} lines | ${REFERENCE_VOICE} PER | synth PER on those lines |`, "|---|---|---|---|---|---|---|");
for (const s of results) {
  out.push(`| ${s.name} | ${s.synth.lines} | ${s.synth.n} | ${pct(s.synth.per())} | ${s.ref?.lines ?? "-"} | ${s.ref ? pct(s.ref.per()) : "-"} | ${s.ref ? pct(s.synthSame.per()) : "-"} |`);
}
out.push(`| all | ${all.lines} | ${all.n} | ${pct(all.per())} | ${allRef?.lines ?? "-"} | ${allRef ? pct(allRef.per()) : "-"} | ${allRef ? pct(allSame.per()) : "-"} |`, "");

out.push("## By class, all sets", "");
out.push("Synth on every line; then the synth and the reference on the lines the reference reads. `sub`/`del`: substitutions and deletions (misses) of that class's phonemes. `share of errors`: the class's part of all the synth's substitutions and deletions.", "");
out.push(`| class | n | synth err | sub | del | share of errors | top substitutes | synth err (ref lines) | ${REFERENCE_VOICE} err | ${REFERENCE_VOICE} sub | ${REFERENCE_VOICE} del | ${REFERENCE_VOICE} top substitutes |`);
out.push("|---|---|---|---|---|---|---|---|---|---|---|---|");
const totalErr = all.all.sub + all.all.del;
for (const c of CLASS_NAMES) {
  const t = all.byClass.get(c);
  const rt = allRef?.byClass.get(c);
  if (!t) continue;
  out.push(`| ${c} | ${t.n} | ${pct(errRate(t))} | ${t.sub} | ${t.del} | ${pct((t.sub + t.del) / (totalErr || 1))} | ${subsTxt(t)} | ${cell(allSame.byClass.get(c))} | ${cell(rt)} | ${rt?.sub ?? "-"} | ${rt?.del ?? "-"} | ${subsTxt(rt)} |`);
}
out.push(`| all | ${all.all.n} | ${pct(errRate(all.all))} | ${all.all.sub} | ${all.all.del} | 100% | insertions: ${all.ins} | ${cell(allSame.all)} | ${cell(allRef?.all)} | ${allRef?.all.sub ?? "-"} | ${allRef?.all.del ?? "-"} | insertions: ${allRef?.ins ?? "-"} |`, "");

for (const [title, m] of [["next", all.byClassNext], ["previous", all.byClassPrev]] as const) {
  out.push(`## Synth error rate by ${title} neighbour, all sets`, "");
  out.push(`A pause is a gap in the synth's phoneme timings (a word or clause break) or the line's edge. Cells: error rate (count).`, "");
  out.push(`| class | ${CTXS.join(" | ")} |`, `|---|${CTXS.map(() => "---").join("|")}|`);
  for (const c of CLASS_NAMES) {
    const cm = m.get(c);
    if (cm) out.push(`| ${c} | ${CTXS.map((x) => cell(cm.get(x))).join(" | ")} |`);
  }
  out.push("");
}

out.push("## Per phoneme, all sets", "");
out.push(`| phoneme | class | n | synth err | sub | del | top substitutes | ${REFERENCE_VOICE} err (its lines) |`, "|---|---|---|---|---|---|---|---|");
const phones = [...all.byPhone.entries()].sort((a, b) => errRate(b[1]) - errRate(a[1]) || b[1].n - a[1].n);
for (const [p, t] of phones) out.push(`| ${p} | ${phoneClass(p)} | ${t.n} | ${pct(errRate(t))} | ${t.sub} | ${t.del} | ${subsTxt(t)} | ${cell(allRef?.byPhone.get(p))} |`);
out.push("");
out.push(`Most frequent insertions (synth): ${[...all.insertions.entries()].sort((a, b) => b[1] - a[1]).slice(0, 10).map(([h, n]) => `${h} ${n}`).join(", ")}`, "");

if (allSegs.length > 0) {
  const tr = (x: number[]) => x.map((v) => v.toFixed(2)).join(" / ");
  out.push("## Recognizer posteriors over the synth's segments, all sets", "");
  out.push(`From the synth's own phoneme boundaries (voicerender --timings) and the recognizer's 20 ms frames. \`target\`: mean probability of the expected phoneme over the segment; \`blank\`: of the CTC blank; \`peak\`: the expected phoneme's highest probability from 30 ms before to 30 ms after the segment; \`heard\`: share of segments whose peak passes 0.5; trajectory: the expected phoneme's probability at ${TRAJ_LABELS.join(" / ")}; rivals: the other phoneme most probable over the segment, how often.`, "");
  const group = (key: (s: SegStat) => string, order: string[]) => {
    out.push("| group | n | target | blank | peak | heard | trajectory | top rivals | heard when right | heard when wrong |", "|---|---|---|---|---|---|---|---|---|---|");
    for (const g of order) {
      const ss = allSegs.filter((s) => key(s) === g);
      if (ss.length === 0) continue;
      const sm = summarize(ss);
      const ok = summarize(ss.filter((s) => s.kind === "eq"));
      const bad = summarize(ss.filter((s) => s.kind !== "eq"));
      out.push(`| ${g} | ${sm.n} | ${sm.target.toFixed(2)} | ${sm.blank.toFixed(2)} | ${sm.peak.toFixed(2)} | ${pct(sm.heard)} | ${tr(sm.traj)} | ${sm.rivals.map(([p, n]) => `${p} ${n}`).join(", ")} | ${ok.n ? pct(ok.heard) : "-"} | ${bad.n ? pct(bad.heard) : "-"} |`);
    }
    out.push("");
  };
  out.push("### By class", "");
  group((s) => phoneClass(s.ref), CLASS_NAMES);
  out.push("### By phoneme (worst synth error rate first)", "");
  group((s) => s.ref, phones.map(([p]) => p));
}

const md = join(dir, "diagnosis.md");
writeFileSync(md, out.join("\n") + "\n");

const json = (b: Breakdown) => ({
  lines: b.lines, n: b.n, ins: b.ins, per: b.per(),
  classes: Object.fromEntries([...b.byClass.entries()].map(([c, t]) => [c, { n: t.n, sub: t.sub, del: t.del, subs: topSubs(t, 5) }])),
  phones: Object.fromEntries([...b.byPhone.entries()].map(([p, t]) => [p, { n: t.n, sub: t.sub, del: t.del, subs: topSubs(t, 5) }])),
});
const summary = {
  dir,
  sets: Object.fromEntries(results.map((s) => [s.name, { synth: json(s.synth), ...(s.ref ? { synthSame: json(s.synthSame), ref: json(s.ref) } : {}) }])),
  all: { synth: json(all), ...(allRef ? { synthSame: json(allSame), ref: json(allRef) } : {}) },
  posteriors: Object.fromEntries(CLASS_NAMES.map((c) => [c, summarize(allSegs.filter((s) => phoneClass(s.ref) === c))])),
};
writeFileSync(join(dir, "summary.json"), JSON.stringify(summary, null, 2));
console.log(`wrote ${md} and ${join(dir, "summary.json")}`);
