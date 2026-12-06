// compare.ts -- configurations side by side (#447): the summary.json that diagnose.ts wrote for each
// evaluation directory, against the first one (the baseline). Pooled PER per set and the change in
// points; a change of 3 points or more pooled on the holdout set is marked as a signal (about twice
// the binomial standard error of a 1500-phoneme set). Then the change per phoneme class, pooled over
// every set and on the holdout alone, and optionally per phoneme.
// Usage (through tools/dev): tools/dev critic compare <base dir> <dir>... [--phones HH,B,D]
import { readFileSync } from "node:fs";
import { basename, join } from "node:path";
import { CLASS_NAMES } from "./breakdown.ts";

interface Cls { n: number; sub: number; del: number }
interface Part { lines: number; n: number; ins: number; per: number; classes: Record<string, Cls>; phones: Record<string, Cls> }
interface Summary { sets: Record<string, { synth: Part }>; all: { synth: Part } }

export const SIGNAL_POINTS = 3;

const args = process.argv.slice(2);
const pi = args.indexOf("--phones");
const phones = pi >= 0 ? args[pi + 1].split(",") : [];
const dirs = args.filter((a, i) => !a.startsWith("--") && !(pi >= 0 && i === pi + 1));
if (dirs.length < 2) {
  console.error("usage: compare.ts <base dir> <dir>... [--phones P,Q]");
  process.exit(1);
}
const sums = dirs.map((d) => ({ name: basename(d.replace(/\/$/, "")), s: JSON.parse(readFileSync(join(d, "summary.json"), "utf8")) as Summary }));
const base = sums[0];
const SETS = ["train", "holdout", "phonemes"];

const pts = (x: number) => (100 * x).toFixed(1);
const delta = (x: number) => `${x >= 0 ? "+" : ""}${(100 * x).toFixed(1)}`;
const rate = (c: Cls | undefined) => (c && c.n ? (c.sub + c.del) / c.n : NaN);
const part = (s: Summary, set: string) => (set === "all" ? s.all.synth : s.sets[set]?.synth);

const out: string[] = [];
out.push(`Pooled PER without stress (%), and the change from ${base.name} in points. Signal: holdout changed by ${SIGNAL_POINTS} points or more.`, "");
out.push(`| config | ${[...SETS, "all"].map((x) => `${x} | Δ`).join(" | ")} | signal |`, `|---|${[...SETS, "all"].map(() => "---|---").join("|")}|---|`);
for (const { name, s } of sums) {
  const cells = [...SETS, "all"].map((set) => {
    const p = part(s, set);
    const b = part(base.s, set);
    return p ? `${pts(p.per)} | ${name === base.name ? "" : delta(p.per - b.per)}` : "- | -";
  });
  const h = part(s, "holdout");
  const hb = part(base.s, "holdout");
  const d = h && hb ? h.per - hb.per : 0;
  const sig = name === base.name ? "base" : Math.abs(100 * d) >= SIGNAL_POINTS ? (d < 0 ? "better" : "worse") : "";
  out.push(`| ${name} | ${cells.join(" | ")} | ${sig} |`);
}
out.push("");

for (const set of ["all", "holdout"]) {
  out.push(`Change in error rate per class (points), ${set === "all" ? "pooled over every set" : "holdout only"}; the baseline row gives the rate (%) and count.`, "");
  out.push(`| config | ${CLASS_NAMES.join(" | ")} |`, `|---|${CLASS_NAMES.map(() => "---").join("|")}|`);
  for (const { name, s } of sums) {
    const p = part(s, set);
    const b = part(base.s, set);
    out.push(`| ${name} | ${CLASS_NAMES.map((c) => {
      if (name === base.name) return b.classes[c] ? `${pts(rate(b.classes[c]))} (${b.classes[c].n})` : "-";
      const v = rate(p?.classes[c]) - rate(b.classes[c]);
      return Number.isNaN(v) ? "-" : delta(v);
    }).join(" | ")} |`);
  }
  out.push("");
}

if (phones.length > 0) {
  out.push("Change in error rate per phoneme (points), pooled over every set; the baseline row gives the rate (%) and count.", "");
  out.push(`| config | ${phones.join(" | ")} |`, `|---|${phones.map(() => "---").join("|")}|`);
  for (const { name, s } of sums) {
    out.push(`| ${name} | ${phones.map((p) => {
      const b = base.s.all.synth.phones[p];
      if (name === base.name) return b ? `${pts(rate(b))} (${b.n})` : "-";
      const v = rate(s.all.synth.phones[p]) - rate(b);
      return Number.isNaN(v) ? "-" : delta(v);
    }).join(" | ")} |`);
  }
  out.push("");
}
console.log(out.join("\n"));
