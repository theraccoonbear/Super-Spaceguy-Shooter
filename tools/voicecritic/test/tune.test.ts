import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { parseIni } from "../src/corpus.ts";
import {
  buildParams, changed, clampQuantize, drift, formatValue, PROSODY_KNOBS, shippedValues, valid, writeIni,
} from "../src/params.ts";
import {
  accept, adapt, applyChanges, type Config, DEFAULT_CONFIG, errorStats, objective, propose, Rng, type SearchState,
  subsetFor, subsetPasses, tally, type TuneLine,
} from "../src/search.ts";
import { loadState, saveState, STATE_VERSION, type TuneState } from "../src/tune-state.ts";

const repo = (p: string) => fileURLToPath(new URL(`../../../${p}`, import.meta.url));
const formantsText = readFileSync(repo("assets/config/speech_formants.ini"), "utf8");
const prosodyText = readFileSync(repo("assets/config/speech.ini"), "utf8");
const params = buildParams(formantsText, prosodyText);
const byKey = (k: string) => params.find((p) => p.key === k)!;

describe("parameters and bounds", () => {
  it("covers every shipped formants key but level.output, plus the ten prosody knobs", () => {
    const keys = [...parseIni(formantsText).keys()];
    expect(keys.length).toBe(171);
    expect(params.filter((p) => p.file === "formants").map((p) => p.key)).toEqual(keys.filter((k) => k !== "level.output"));
    expect(params.filter((p) => p.file === "prosody").length).toBe(10);
  });

  it("holds the shipped value inside every parameter's bounds, on its grid", () => {
    for (const p of params) {
      expect(p.lo, p.key).toBeLessThanOrEqual(p.shipped);
      expect(p.hi, p.key).toBeGreaterThanOrEqual(p.shipped);
      expect(p.hi, p.key).toBeGreaterThan(p.lo);
      expect(clampQuantize(p, p.shipped), p.key).toBe(p.shipped);
    }
  });

  it("keeps formants in a voice's range and within the relative limits", () => {
    const f1 = byKey("AA.f1"), f2 = byKey("IY.f2"), f3 = byKey("IY.f3");
    expect([f1.lo, f1.hi]).toEqual([547.5, 912.5]);
    expect(f2.hi).toBe(2862.5);
    expect(f3.hi).toBe(3600);
    expect(byKey("IY.f1").lo).toBe(202.5);
    expect(byKey("HH.hp").hi).toBe(0.99);
  });

  it("lets R and ER reach a rhotic F3 below the other phonemes' floor (#472)", () => {
    const r = byKey("R.f3"), er = byKey("ER.f3");
    expect([r.lo, r.hi]).toEqual([1100, 1677]);
    expect([er.lo, er.hi]).toEqual([1100, 1852.5]);
    expect(byKey("L.f3").lo).toBe(2160);
  });

  it("clamps into the bounds and rounds to the grid", () => {
    const p = byKey("AA.f1");
    expect(clampQuantize(p, 10000)).toBe(910);
    expect(clampQuantize(p, 0)).toBe(550);
    expect(clampQuantize(p, 733)).toBe(735);
    const g = byKey("glide_pitch");
    expect(clampQuantize(g, 0.7)).toBe(1);
    expect(clampQuantize(byKey("nasal_lowpass"), 0.07612)).toBe(0.076);
  });

  it("registers the prosody knobs with the ranges and steps speech.bas gives them", () => {
    const src = readFileSync(repo("src/audio/speech.bas"), "utf8");
    const found = [...src.matchAll(/SPK_PkDefine SPK_PK_\w+, "(\w+)", [\d.]+, ([\d.]+), ([\d.]+), ([\d.]+)/g)]
      .map((m) => [m[1], Number(m[2]), Number(m[3]), Number(m[4])]);
    expect(found).toEqual(PROSODY_KNOBS);
  });

  it("writes plain decimals the BASIC loader reads", () => {
    expect(formatValue(byKey("dur.vowel.primary"), 9000)).toBe("9000");
    expect(formatValue(byKey("nasal_lowpass"), 0.0005)).toBe("0.0005");
    expect(formatValue(byKey("level.burst"), 0.4)).toBe("0.4");
  });

  it("writes values in place and keeps the comments", () => {
    const v = { ...shippedValues(params), "AA.f1": 800, "table.q1": 10.5 };
    const out = writeIni(formantsText, params, v, "formants", "; header\n");
    expect(out.startsWith("; header\n; speech_formants.ini")).toBe(true);
    const back = parseIni(out);
    expect(back.get("AA.f1")).toBe("800");
    expect(back.get("table.q1")).toBe("10.5");
    expect(back.get("level.output")).toBe("0.45");
    expect(out.split("\n").filter((l) => l.startsWith(";")).length).toBe(formantsText.split("\n").filter((l) => l.startsWith(";")).length + 1);
    expect(changed(params, v).map((p) => p.key)).toEqual(["AA.f1", "table.q1"]);
  });

  it("refuses formants out of order", () => {
    const v = shippedValues(params);
    expect(valid(v)).toBe(true);
    expect(valid({ ...v, "R.f2": 1750 })).toBe(false);
  });
});

describe("drift penalty", () => {
  it("is zero at the shipped values and squared over half the bounds' width", () => {
    const v = shippedValues(params);
    expect(drift(params, v)).toBe(0);
    const p = byKey("AA.f1");
    const hw = (p.hi - p.lo) / 2;
    expect(drift(params, { ...v, "AA.f1": p.shipped + hw / 2 })).toBeCloseTo(0.25, 12);
    expect(drift(params, { ...v, "AA.f1": p.shipped - hw / 2, "AA.f2": byKey("AA.f2").hi })).toBeCloseTo(0.25 + 1, 12);
  });

  it("can turn a PER gain into a rejection", () => {
    const cfg: Config = { ...DEFAULT_CONFIG, lambda: 0.01 };
    const cur = objective(cfg, { err: 100, n: 1000 }, 0);
    expect(cur).toBe(0.1);
    expect(accept(objective(cfg, { err: 99, n: 1000 }, 0.05), cur)).toBe(true);
    expect(accept(objective(cfg, { err: 99, n: 1000 }, 0.2), cur)).toBe(false);
    expect(accept(objective({ ...cfg, lambda: 0 }, { err: 99, n: 1000 }, 0.2), cur)).toBe(true);
  });
});

describe("acceptance", () => {
  it("accepts only a strictly lower objective", () => {
    expect(accept(0.5, 0.5)).toBe(false);
    expect(accept(0.4999, 0.5)).toBe(true);
    expect(accept(0.51, 0.5)).toBe(false);
  });

  it("gates on the subset as if the other lines stayed the same", () => {
    const cfg: Config = { ...DEFAULT_CONFIG, lambda: 0.01 };
    expect(subsetPasses(cfg, 40, 42, 1000, 0, 0)).toBe(true);
    expect(subsetPasses(cfg, 42, 42, 1000, 0, 0)).toBe(false);
    // 2 errors out of 1000 is 0.002; a drift of 0.3 costs 0.003
    expect(subsetPasses(cfg, 40, 42, 1000, 0.3, 0)).toBe(false);
    expect(subsetPasses(cfg, 40, 42, 1000, 0.1, 0)).toBe(true);
  });

  it("weights the phoneme set's lines", () => {
    const lines: TuneLine[] = [
      { id: "a", set: "train", expected: ["N", "AY1", "N"] },
      { id: "b", set: "phonemes", expected: ["M", "AY1", "N"] },
    ];
    const t = tally({ ...DEFAULT_CONFIG, phonemeWeight: 0.5 }, lines, { a: "M AY0 N", b: "M AY1 M" });
    expect(t).toEqual({ err: 1.5, n: 4.5 });
  });
});

const lines: TuneLine[] = [
  { id: "l1", set: "train", expected: "N AY1 N".split(" ") },
  { id: "l2", set: "train", expected: "R EH1 D".split(" ") },
  { id: "l3", set: "phonemes", expected: "HH AA1 T".split(" ") },
  { id: "l4", set: "train", expected: "N OW1 N AH0 M".split(" ") },
];
const rec = { l1: "M AY1 M", l2: "EH1 D", l3: "F AA1 T", l4: "M OW1 N AH0 M" };

describe("confusion-guided proposals", () => {
  it("counts weighted errors per phoneme and the substitutions", () => {
    const s = errorStats(DEFAULT_CONFIG, lines, rec);
    expect(s.phoneErr[0]).toEqual(["N", 3]);
    expect(s.confusions[0]).toEqual(["N", "M", 3]);
    expect(s.phoneErr.find(([p]) => p === "HH")).toEqual(["HH", 0.5]);
  });

  it("tries a proposal first on the lines with the most of its phonemes", () => {
    expect(subsetFor(lines, ["N"], 2, 1).ids).toEqual(["l1", "l4"]);
    expect(subsetFor(lines, ["R"], 5, 1).ids).toEqual(["l2"]);
    const g = subsetFor(lines, [], 2, 7);
    expect(g.ids.length).toBe(2);
    expect(g.rng).not.toBe(7);
  });

  const runProposals = (s: SearchState, n: number, from = 0) => {
    const out = [];
    let v = shippedValues(params);
    const stats = errorStats(DEFAULT_CONFIG, lines, rec);
    for (let i = from; i < from + n; i++) {
      const p = propose(DEFAULT_CONFIG, params, v, stats, s);
      for (const c of p.changes) {
        const prm = byKey(c.key);
        expect(c.to).toBeGreaterThanOrEqual(prm.lo);
        expect(c.to).toBeLessThanOrEqual(prm.hi);
      }
      const ok = i % 3 === 0;
      adapt(s, p, ok);
      if (ok) v = applyChanges(v, p.changes);
      out.push(p);
    }
    return out;
  };

  it("makes the same proposals from the same seed, and others from another", () => {
    const a = runProposals({ rng: 440, scale: {}, lastAccepted: null }, 30);
    const b = runProposals({ rng: 440, scale: {}, lastAccepted: null }, 30);
    const c = runProposals({ rng: 441, scale: {}, lastAccepted: null }, 30);
    expect(b).toEqual(a);
    expect(c).not.toEqual(a);
    expect(a.some((p) => p.kind === "repeat")).toBe(true);
    expect(a.some((p) => p.kind === "global")).toBe(true);
    expect(new Set(a.flatMap((p) => p.changes.map((c) => c.key))).size).toBeGreaterThan(10);
  });

  it("aims a phoneme proposal at that phoneme's parameters", () => {
    const s: SearchState = { rng: 1, scale: {}, lastAccepted: null };
    const stats = errorStats(DEFAULT_CONFIG, lines, rec);
    for (let i = 0; i < 40; i++) {
      const p = propose(DEFAULT_CONFIG, params, shippedValues(params), stats, s);
      for (const c of p.changes) {
        const ph = byKey(c.key).phones;
        if (p.kind === "global") expect(ph).toEqual([]);
        else expect(ph.some((x) => p.phones.includes(x))).toBe(true);
      }
    }
  });

  it("shrinks a parameter's step after a rejection and grows it after an acceptance, within limits", () => {
    const s: SearchState = { rng: 1, scale: {}, lastAccepted: null };
    const p = { kind: "phone" as const, target: "N", phones: ["N"], changes: [{ key: "N.f2", from: 1700, to: 1650 }] };
    adapt(s, p, false);
    expect(s.scale["N.f2"]).toBeCloseTo(0.92);
    for (let i = 0; i < 100; i++) adapt(s, p, false);
    expect(s.scale["N.f2"]).toBe(0.15);
    for (let i = 0; i < 100; i++) adapt(s, p, true);
    expect(s.scale["N.f2"]).toBe(3);
    expect(s.lastAccepted).toEqual(p.changes);
  });

  it("draws the same numbers from a restored generator", () => {
    const a = new Rng(5);
    a.next(); a.normal();
    const b = new Rng(a.state);
    expect([b.next(), b.normal(), b.int(10)]).toEqual([a.next(), a.normal(), a.int(10)]);
  });
});

describe("checkpoint", () => {
  it("resumes a run exactly where it stopped", () => {
    const whole = runSplit(null);
    const dir = mkdtempSync(join(tmpdir(), "tune-test-"));
    try {
      expect(runSplit(join(dir, "state.json"))).toEqual(whole);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});

/** 20 proposals; with a path, the state is saved after 8 and loaded back before going on. */
function runSplit(path: string | null) {
  const cfg: Config = { ...DEFAULT_CONFIG };
  let st: TuneState = {
    version: STATE_VERSION, run: "t", config: cfg, lines, values: shippedValues(params),
    search: { rng: cfg.seed, scale: {}, lastAccepted: null }, start: rec, current: rec, holdoutNow: {}, valuesAtHoldout: null,
    holdout: [], reference: [], objective: 1, steps: [],
    counts: { proposals: 0, accepted: 0, subsetEvals: 0, fullEvals: 0, holdoutEvals: 0, linesRecognized: 0, rejectStreak: 0, rejectedByPenalty: 0 },
    timing: { wallMs: 0, fullMs: 0, holdoutMs: 0, invocations: 0 }, done: "",
  };
  const log: unknown[] = [];
  for (let i = 0; i < 20; i++) {
    if (path && i === 8) {
      saveState(path, st);
      st = loadState(path)!;
    }
    const p = propose(cfg, params, st.values, errorStats(cfg, st.lines, st.current), st.search);
    const sub = subsetFor(st.lines, p.phones, 2, st.search.rng);
    st.search.rng = sub.rng;
    const ok = (i * 7) % 5 === 1;
    adapt(st.search, p, ok);
    if (ok) st.values = applyChanges(st.values, p.changes);
    log.push([p, sub.ids]);
  }
  return { log, values: st.values, search: st.search };
}

