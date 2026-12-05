// tune.ts -- the voice tuner (#440): searches speech_formants.ini (and the prosody knobs of speech.ini)
// for values the phoneme recognizer understands better, close to the shipped ones.
//
// Each proposal moves one to three parameters tied to the phonemes with the most errors (or to both
// sides of a top confusion, or a global parameter), renders the lines richest in those phonemes with
// tools/voicerender.bas, and recognizes them. Only if those lines improve are the rest of train and
// the phoneme set rendered; the step is accepted only if the full objective improves:
//   weighted stress-stripped PER (train, phoneme set at --phoneme-weight) + lambda x drift
// where drift sums each parameter's squared move over half its bounds' width (src/params.ts holds
// the bounds). The holdout is never used to accept: it is scored at the start, every
// --holdout-every accepted steps and when the run ends (a plateau, or an invocation with --final).
// Deterministic: seeded RNG, seeded renders, deterministic recognizer.
//
// Runs in chunks: state.json is written after every proposal and an invocation stops before
// --max-minutes runs out (writing the candidate and report.md first); the same command resumes.
// --final ends the run: no more proposals, the holdout is scored for the final candidate.
// Output in builds/voicecritic/tune/<run>/: speech_formants.ini, speech.ini (only if a prosody knob
// moved), report.md, state.json. Nothing under assets/ is written.
//
// Usage (through tools/dev): tools/dev critic tune [--run NAME] [--max-minutes M] [--lambda L]
//   [--seed N] [--phoneme-weight W] [--subset-lines N] [--holdout-every N] [--plateau N] [--step S]
//   [--report-only] [--final]
// The search settings apply when a run starts; a resumed run keeps the ones it started with.
import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { performance } from "node:perf_hooks";
import { loadPcm16k } from "./audio.ts";
import { loadRecognizer, type Recognizer, recognizePcm } from "./model.ts";
import { buildParams, changed, drift, type IniName, type Param, shippedValues, type Values, writeIni } from "./params.ts";
import { buildReport, setScore } from "./report.ts";
import { perBare, readManifest, type Row } from "./score.ts";
import {
  accept, adapt, applyChanges, type Config, DEFAULT_CONFIG, errorStats, objective, propose, subsetFor, subsetPasses,
  tally, type TuneLine,
} from "./search.ts";
import { loadState, saveState, STATE_VERSION, type TuneState } from "./tune-state.ts";

const FORMANTS = "assets/config/speech_formants.ini";
const PROSODY = "assets/config/speech.ini";
const CORPUS = "tools/voicecritic/corpus";
const VOICERENDER = process.env.VOICERENDER ?? "builds/voicerender";
const SETS = ["train", "phonemes", "holdout"] as const;

const argv = process.argv.slice(2);
const opt = (name: string) => {
  const i = argv.indexOf(name);
  return i >= 0 ? argv[i + 1] : undefined;
};
const num = (name: string, def: number) => {
  const v = opt(name);
  if (v === undefined) return def;
  const n = Number(v);
  if (!Number.isFinite(n)) throw new Error(`${name}: not a number: ${v}`);
  return n;
};
const run = opt("--run") ?? "default";
if (!/^[A-Za-z0-9._-]+$/.test(run)) throw new Error(`--run: letters, digits, . _ - only: ${run}`);
const budgetMs = num("--max-minutes", 8) * 60000;
const reportOnly = argv.includes("--report-only");
const final = argv.includes("--final");
const askedConfig: Config = {
  seed: num("--seed", DEFAULT_CONFIG.seed),
  lambda: num("--lambda", DEFAULT_CONFIG.lambda),
  phonemeWeight: num("--phoneme-weight", DEFAULT_CONFIG.phonemeWeight),
  subsetLines: num("--subset-lines", DEFAULT_CONFIG.subsetLines),
  holdoutEvery: num("--holdout-every", DEFAULT_CONFIG.holdoutEvery),
  plateau: num("--plateau", DEFAULT_CONFIG.plateau),
  step: num("--step", DEFAULT_CONFIG.step),
};

const runDir = join("builds/voicecritic/tune", run);
const statePath = join(runDir, "state.json");
const formantsText = readFileSync(FORMANTS, "utf8");
const prosodyText = readFileSync(PROSODY, "utf8");
const params = buildParams(formantsText, prosodyText);
const t0 = performance.now();
const elapsed = () => performance.now() - t0;

// Corpus lines by id, as voicerender reads them.
const corpus = new Map<string, { raw: string; set: (typeof SETS)[number] }>();
for (const set of SETS) {
  for (const raw of readFileSync(join(CORPUS, `${set}.txt`), "utf8").split("\n")) {
    const l = raw.replace(/\r$/, "");
    if (l.trim() === "" || l.startsWith("#")) continue;
    const id = l.split("\t")[0];
    if (corpus.has(id)) throw new Error(`corpus: line id ${id} twice`);
    corpus.set(id, { raw: l, set });
  }
}

function writeCandidate(dir: string, v: Values, header: string): { formants: string; prosody: string } {
  const files = { formants: join(dir, "speech_formants.ini"), prosody: join(dir, "speech.ini") };
  for (const f of ["formants", "prosody"] as IniName[]) {
    writeFileSync(files[f], writeIni(f === "formants" ? formantsText : prosodyText, params, v, f, header));
  }
  return files;
}

let state: TuneState;
let r: Recognizer;

/** Render the lines with these values and recognize them: recognized phonemes per id, and the manifest rows. */
async function evaluate(v: Values, ids: string[], tag: string): Promise<{ rec: Record<string, string>; rows: Row[] }> {
  const dir = join(runDir, "work", tag);
  rmSync(dir, { recursive: true, force: true });
  mkdirSync(dir, { recursive: true });
  const ini = writeCandidate(dir, v, "");
  const lines = join(dir, "lines.txt");
  writeFileSync(lines, ids.map((id) => corpus.get(id)!.raw).join("\n") + "\n");
  execFileSync(VOICERENDER, ["--formants", ini.formants, "--prosody", ini.prosody, lines, join(dir, "wav")], {
    stdio: ["ignore", "ignore", "inherit"],
  });
  const rows = readManifest(join(dir, "wav"));
  const rec: Record<string, string> = {};
  for (const row of rows) rec[row.id] = (await recognizePcm(r, loadPcm16k(join(dir, "wav", row.wav)))).phonemes.join(" ");
  state.counts.linesRecognized += rows.length;
  return { rec, rows };
}

const linesOf = (...sets: string[]) => state.lines.filter((l) => sets.includes(l.set));

function checkpoint(wallBase: number): void {
  state.timing.wallMs = wallBase + elapsed();
  saveState(statePath, state);
}

async function scoreHoldout(): Promise<void> {
  const t = performance.now();
  const ho = linesOf("holdout");
  const { rec } = await evaluate(state.values, ho.map((l) => l.id), "holdout");
  state.counts.holdoutEvals++;
  state.holdoutNow = rec;
  state.valuesAtHoldout = { ...state.values };
  const s = setScore("holdout", ho, rec);
  state.holdout.push({ accepted: state.counts.accepted, proposals: state.counts.proposals, per: perBare(s), err: s.errBare, n: s.phonemes });
  state.timing.holdoutMs = performance.now() - t;
  console.log(`holdout after ${state.counts.accepted} accepted steps: ${(100 * perBare(s)).toFixed(1)}% (${s.errBare}/${s.phonemes})`);
}

async function init(): Promise<void> {
  const shipped = shippedValues(params);
  state = {
    version: STATE_VERSION, run, config: askedConfig, lines: [], values: shipped,
    search: { rng: askedConfig.seed >>> 0, scale: {}, lastAccepted: null },
    start: {}, current: {}, holdoutNow: {}, valuesAtHoldout: null, holdout: [], reference: [], objective: 0, steps: [],
    counts: { proposals: 0, accepted: 0, subsetEvals: 0, fullEvals: 0, holdoutEvals: 0, linesRecognized: 0, rejectStreak: 0, rejectedByPenalty: 0 },
    timing: { wallMs: 0, fullMs: 0, holdoutMs: 0, invocations: 0 },
    done: "",
  };
  const ids = [...corpus.keys()].filter((id) => corpus.get(id)!.set !== "holdout");
  const hoIds = [...corpus.keys()].filter((id) => corpus.get(id)!.set === "holdout");
  let t = performance.now();
  const a = await evaluate(shipped, ids, "start");
  state.timing.fullMs = performance.now() - t;
  t = performance.now();
  const b = await evaluate(shipped, hoIds, "start-holdout");
  state.timing.holdoutMs = performance.now() - t;
  state.counts.fullEvals++;
  state.counts.holdoutEvals++;
  for (const row of [...a.rows, ...b.rows]) state.lines.push({ id: row.id, set: corpus.get(row.id)!.set, expected: row.expected });
  state.start = { ...a.rec, ...b.rec };
  state.current = { ...a.rec };
  state.holdoutNow = { ...b.rec };
  state.valuesAtHoldout = { ...shipped };
  const ho = setScore("holdout", linesOf("holdout"), b.rec);
  state.holdout.push({ accepted: 0, proposals: 0, per: perBare(ho), err: ho.errBare, n: ho.phonemes });
  state.objective = objective(state.config, tally(state.config, linesOf("train", "phonemes"), state.current), 0);

  // The reference voice, once, for context: flite rms reads each line that has text.
  for (const [tag, rows] of [["start", a.rows], ["start-holdout", b.rows]] as const) {
    const dir = join(runDir, "work", tag, "wav");
    execFileSync("node", ["tools/voicecritic/src/reference.ts", dir], { stdio: ["ignore", "ignore", "inherit"] });
    for (const set of SETS) {
      const mine = rows.filter((row) => corpus.get(row.id)!.set === set && existsSync(join(dir, "ref", "rms", `${row.id}.wav`)));
      if (mine.length === 0) continue;
      const rec: Record<string, string> = {};
      for (const row of mine) rec[row.id] = (await recognizePcm(r, loadPcm16k(join(dir, "ref", "rms", `${row.id}.wav`)))).phonemes.join(" ");
      const ls = state.lines.filter((l) => rec[l.id] !== undefined);
      const ref = setScore(set, ls, rec), syn = setScore(set, ls, state.start);
      state.reference.push({ set, lines: ref.lines.length, phonemes: ref.phonemes, per: perBare(ref), synthStart: perBare(syn), ids: ls.map((l) => l.id) });
    }
  }
  const tr = setScore("train", linesOf("train"), state.current), ph = setScore("phonemes", linesOf("phonemes"), state.current);
  console.log(`start: train ${(100 * perBare(tr)).toFixed(1)}%, phonemes ${(100 * perBare(ph)).toFixed(1)}%, holdout ${(100 * perBare(ho)).toFixed(1)}%; objective ${state.objective.toFixed(4)}`);
  for (const x of state.reference) console.log(`reference rms ${x.set}: ${(100 * x.per).toFixed(1)}% on ${x.lines} lines (synth ${(100 * x.synthStart).toFixed(1)}%)`);
}

function finish(): void {
  mkdirSync(runDir, { recursive: true });
  const header = `; candidate from tools/dev critic tune --run ${run} (#440): not the shipped voice; see report.md\n`;
  const files = writeCandidate(runDir, state.values, header);
  if (!changed(params, state.values).some((p) => p.file === "prosody")) rmSync(files.prosody, { force: true });
  writeFileSync(join(runDir, "report.md"), buildReport(state, params));
  console.log(`wrote ${runDir}/report.md and the candidate ${files.formants}${existsSync(files.prosody) ? ` and ${files.prosody}` : ""}`);
}

const fmt = (x: number) => (100 * x).toFixed(2);

async function main(): Promise<void> {
  mkdirSync(runDir, { recursive: true });
  const loaded = loadState(statePath);
  if (reportOnly) {
    if (!loaded) throw new Error(`no ${statePath}`);
    state = loaded;
    finish();
    return;
  }
  r = await loadRecognizer();
  let wallBase = 0;
  if (loaded) {
    state = loaded;
    wallBase = state.timing.wallMs;
    const differs = (Object.keys(askedConfig) as (keyof Config)[]).filter((k) => argv.includes(`--${k.replace(/[A-Z]/g, (c) => `-${c.toLowerCase()}`)}`) && askedConfig[k] !== state.config[k]);
    if (differs.length > 0) console.log(`run ${run} keeps the settings it started with (${differs.map((k) => `${k}=${state.config[k]}`).join(", ")})`);
    console.log(`resuming ${run}: ${state.counts.proposals} proposals, ${state.counts.accepted} accepted, objective ${state.objective.toFixed(4)}`);
  } else {
    console.log(`new run ${run}: lambda ${askedConfig.lambda}, seed ${askedConfig.seed}, ${params.length} parameters`);
    await init();
  }
  state.timing.invocations++;
  checkpoint(wallBase);
  const cfg = state.config;
  const tuning = linesOf("train", "phonemes");
  const nFull = tally(cfg, tuning, state.current).n;
  while (!state.done) {
    if (final) state.done = "ended with --final";
    if (state.done || elapsed() + state.timing.fullMs * 1.2 + 10000 > budgetMs) break;
    const tProp = performance.now();
    const stats = errorStats(cfg, tuning, state.current);
    const prop = propose(cfg, params, state.values, stats, state.search);
    state.counts.proposals++;
    const cand = applyChanges(state.values, prop.changes);
    const dCand = drift(params, cand), dCur = drift(params, state.values);
    const sub = subsetFor(tuning, prop.phones, cfg.subsetLines, state.search.rng);
    state.search.rng = sub.rng;
    const subIds = new Set(sub.ids);
    const subLines = tuning.filter((l) => subIds.has(l.id));
    const { rec: recSub } = await evaluate(cand, sub.ids, "subset");
    state.counts.subsetEvals++;
    const cs = tally(cfg, subLines, recSub), us = tally(cfg, subLines, state.current);
    let accepted = false;
    let note = `subset ${us.err}->${cs.err}`;
    if (subsetPasses(cfg, cs.err, us.err, nFull, dCand, dCur)) {
      const restIds = tuning.filter((l) => !subIds.has(l.id)).map((l) => l.id);
      const recRest = restIds.length > 0 ? (await evaluate(cand, restIds, "rest")).rec : {};
      state.counts.fullEvals++;
      const rec = { ...state.current, ...recSub, ...recRest };
      const full = tally(cfg, tuning, rec);
      const obj = objective(cfg, full, dCand);
      const curPer = tally(cfg, tuning, state.current);
      note += `, full ${fmt(curPer.err / curPer.n)}%->${fmt(full.err / full.n)}% obj ${state.objective.toFixed(4)}->${obj.toFixed(4)}`;
      state.timing.fullMs = performance.now() - tProp;
      if (accept(obj, state.objective)) {
        accepted = true;
        state.values = cand;
        state.current = rec;
        state.objective = obj;
        state.counts.accepted++;
        state.steps.push({ n: state.counts.proposals, kind: prop.kind, target: prop.target, changes: prop.changes, objective: obj, per: full.err / full.n, drift: dCand });
      } else if (full.err < curPer.err) {
        state.counts.rejectedByPenalty++;
        note += " (penalty)";
      }
    } else if (cs.err < us.err) {
      state.counts.rejectedByPenalty++;
      note += " (penalty)";
    }
    adapt(state.search, prop, accepted);
    state.counts.rejectStreak = accepted ? 0 : state.counts.rejectStreak + 1;
    const ch = prop.changes.map((c) => `${c.key} ${c.from}->${c.to}`).join(", ");
    console.log(`#${state.counts.proposals} ${prop.kind} ${prop.target}: ${ch}; ${note}${accepted ? " ACCEPTED" : ""}`);
    if (accepted && state.counts.accepted % cfg.holdoutEvery === 0) await scoreHoldout();
    if (state.counts.rejectStreak >= cfg.plateau) state.done = `plateau: ${cfg.plateau} proposals in a row rejected`;
    checkpoint(wallBase);
  }
  if (state.done && JSON.stringify(state.valuesAtHoldout) !== JSON.stringify(state.values)) await scoreHoldout();
  checkpoint(wallBase);
  finish();
  console.log(`${state.done || "budget used"}: ${state.counts.proposals} proposals, ${state.counts.accepted} accepted, objective ${state.objective.toFixed(4)}, wall ${(state.timing.wallMs / 60000).toFixed(1)} min`);
}

await main();
