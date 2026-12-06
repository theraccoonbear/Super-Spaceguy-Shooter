// report.ts -- report.md for a tuning run (#440): PER before and after per set, the holdout over
// the run, the reference voice, per-phoneme and confusion changes, and every changed parameter.
import { changed, drift, formatValue, type Param } from "./params.ts";
import { addLine, emptyScore, pct, perBare, phoneRates, type SetScore, topConfusions } from "./score.ts";
import { type TuneLine } from "./search.ts";
import type { TuneState } from "./tune-state.ts";

export function setScore(name: string, lines: TuneLine[], rec: Record<string, string>): SetScore {
  const s = emptyScore(name);
  for (const l of lines) {
    const r = rec[l.id];
    if (r === undefined) continue;
    addLine(s, { id: l.id, wav: "", text: "", say: "", expected: l.expected }, r === "" ? [] : r.split(" "));
  }
  return s;
}

const pp = (x: number) => `${(100 * x).toFixed(1)}`;
const signed = (x: number) => `${x > 0 ? "+" : ""}${(100 * x).toFixed(1)}`;

function phoneTable(before: SetScore, after: SetScore): string[] {
  const b = new Map(phoneRates(before).map(([p, n, e]) => [p, { n, e }]));
  const a = new Map(phoneRates(after).map(([p, n, e]) => [p, { n, e }]));
  const rows = [...b.keys()].map((p) => ({ p, n: b.get(p)!.n, eb: b.get(p)!.e, ea: a.get(p)?.e ?? 0 }));
  rows.sort((x, y) => x.ea - x.eb - (y.ea - y.eb) || (x.p < y.p ? -1 : 1));
  return [
    "| phoneme | count | before | after | change (points) |",
    "|---|---|---|---|---|",
    ...rows.map((r) => `| ${r.p} | ${r.n} | ${pct(r.eb)} | ${pct(r.ea)} | ${signed(r.ea - r.eb)} |`),
  ];
}

function confusionTable(before: SetScore, after: SetScore, n: number): string[] {
  const tb = topConfusions(before, n), ta = topConfusions(after, n);
  const out = ["| # | before | after |", "|---|---|---|"];
  for (let i = 0; i < n; i++) {
    const f = (x?: [string, number]) => (x ? `${x[0]} (${x[1]})` : "");
    out.push(`| ${i + 1} | ${f(tb[i])} | ${f(ta[i])} |`);
  }
  return out;
}

export function buildReport(s: TuneState, params: Param[]): string {
  const by = (set: string) => s.lines.filter((l) => l.set === set);
  const train = by("train"), ph = by("phonemes"), ho = by("holdout");
  const tuning = [...train, ...ph];
  const sc = (name: string, ls: TuneLine[], rec: Record<string, string>) => setScore(name, ls, rec);
  const t0 = sc("train", train, s.start), t1 = sc("train", train, s.current);
  const p0 = sc("phonemes", ph, s.start), p1 = sc("phonemes", ph, s.current);
  const h0 = sc("holdout", ho, s.start), h1 = sc("holdout", ho, s.holdoutNow);
  const holdoutCurrent = s.valuesAtHoldout !== null && JSON.stringify(s.valuesAtHoldout) === JSON.stringify(s.values);
  const ch = changed(params, s.values);
  const d = drift(params, s.values);
  const w = s.config.phonemeWeight;
  const wper = (a: SetScore, b: SetScore) => (a.errBare + w * b.errBare) / (a.phonemes + w * b.phonemes);
  const mins = (ms: number) => `${(ms / 60000).toFixed(1)} min`;
  const L: string[] = [];
  L.push(`# Voice tuning run \`${s.run}\` (#440)`, "");
  L.push("A candidate for review, not an adopted change: nothing under `assets/` was written. Listen to it in",
    "speechtune before adopting it (see the end of this report).", "");
  L.push(`- status: ${s.done || "in progress (rerun the same command to continue)"}`);
  L.push(`- objective: weighted stress-stripped PER of train and the phoneme set (phoneme set weight ${w}) + lambda x drift; lambda = ${s.config.lambda}`);
  L.push(`- drift (sum over parameters of (move / half the bounds' width)^2): ${d.toFixed(4)}, a penalty of ${(100 * s.config.lambda * d).toFixed(2)} PER points`);
  L.push(`- proposals ${s.counts.proposals}, accepted ${s.counts.accepted}; evaluations: ${s.counts.subsetEvals} subset, ${s.counts.fullEvals} full, ${s.counts.holdoutEvals} holdout; ${s.counts.linesRecognized} lines recognized`);
  L.push(`- rejected because of the drift penalty (PER improved, objective did not): ${s.counts.rejectedByPenalty}`);
  L.push(`- wall time ${mins(s.timing.wallMs)} over ${s.timing.invocations} invocation(s); seed ${s.config.seed}`);
  L.push("", "## Phoneme error rate (stress stripped)", "");
  L.push("| set | lines | phonemes | shipped | candidate | change (points) |", "|---|---|---|---|---|---|");
  L.push(`| train | ${t0.lines.length} | ${t0.phonemes} | ${pct(perBare(t0))} | ${pct(perBare(t1))} | ${signed(perBare(t1) - perBare(t0))} |`);
  L.push(`| phonemes | ${p0.lines.length} | ${p0.phonemes} | ${pct(perBare(p0))} | ${pct(perBare(p1))} | ${signed(perBare(p1) - perBare(p0))} |`);
  L.push(`| train + phonemes (weighted) | | | ${pct(wper(t0, p0))} | ${pct(wper(t1, p1))} | ${signed(wper(t1, p1) - wper(t0, p0))} |`);
  L.push(`| **holdout** (never used to accept) | ${h0.lines.length} | ${h0.phonemes} | ${pct(perBare(h0))} | ${holdoutCurrent ? pct(perBare(h1)) : "not scored yet"} | ${holdoutCurrent ? signed(perBare(h1) - perBare(h0)) : ""} |`);
  if (s.reference.length > 0) {
    L.push("", "Reference voice (flite `rms`) on the lines it can read, next to the synth on the same lines:", "");
    L.push("| set | lines | phonemes | rms | synth shipped | synth candidate |", "|---|---|---|---|---|---|");
    for (const r of s.reference) {
      const ls = s.lines.filter((l) => r.ids.includes(l.id));
      const rec = r.set === "holdout" ? (holdoutCurrent ? s.holdoutNow : null) : s.current;
      const after = rec ? pct(perBare(sc(r.set, ls, rec))) : "not scored yet";
      L.push(`| ${r.set} | ${r.lines} | ${r.phonemes} | ${pct(r.per)} | ${pct(r.synthStart)} | ${after} |`);
    }
  }
  L.push("", "## Holdout over the run", "", "| accepted steps | proposals | holdout PER |", "|---|---|---|");
  for (const h of s.holdout) L.push(`| ${h.accepted} | ${h.proposals} | ${pct(h.per)} (${h.err}/${h.n}) |`);
  L.push("", "## Per phoneme, train + phoneme set (error rate: substitutions and misses)", "", ...phoneTable(sc("", tuning, s.start), sc("", tuning, s.current)));
  if (holdoutCurrent) L.push("", "## Per phoneme, holdout", "", ...phoneTable(h0, h1));
  L.push("", "## Top confusions, train + phoneme set", "", ...confusionTable(sc("", tuning, s.start), sc("", tuning, s.current), 12));
  if (holdoutCurrent) L.push("", "## Top confusions, holdout", "", ...confusionTable(h0, h1, 12));
  L.push("", `## Changed parameters (${ch.length} of ${params.length})`, "");
  L.push("| file | key | shipped | candidate | change | bounds |", "|---|---|---|---|---|---|");
  for (const p of [...ch].sort((a, b) => Math.abs(rel(b, s.values[b.key])) - Math.abs(rel(a, s.values[a.key])) || (a.key < b.key ? -1 : 1))) {
    const v = s.values[p.key];
    const r = p.shipped === 0 ? "from 0" : `${rel(p, v) > 0 ? "+" : ""}${(100 * rel(p, v)).toFixed(1)}%`;
    L.push(`| ${p.file === "formants" ? "speech_formants.ini" : "speech.ini"} | ${p.key} | ${formatValue(p, p.shipped)} | ${formatValue(p, v)} | ${r} | ${formatValue(p, p.lo)} to ${formatValue(p, p.hi)} |`);
  }
  L.push("", "## Accepted steps", "", "| proposal | kind | target | changes | objective | weighted PER |", "|---|---|---|---|---|---|");
  for (const st of s.steps) {
    const c = st.changes.map((x) => `${x.key} ${x.from} -> ${x.to}`).join("; ");
    L.push(`| ${st.n} | ${st.kind} | ${st.target} | ${c} | ${st.objective.toFixed(4)} | ${pp(st.per)}% |`);
  }
  L.push("", "## Audition", "", "```bash",
    `tools/dev speechtune --formants builds/voicecritic/tune/${s.run}/speech_formants.ini${ch.some((p) => p.file === "prosody") ? ` --prosody builds/voicecritic/tune/${s.run}/speech.ini` : ""}`,
    "```", "", "A toggles between the shipped tables and this candidate; the line re-renders at once.", "");
  return L.join("\n");
}

const rel = (p: Param, v: number) => (p.shipped === 0 ? v : (v - p.shipped) / Math.abs(p.shipped));
