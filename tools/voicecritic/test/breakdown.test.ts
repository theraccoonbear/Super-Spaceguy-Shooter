import { describe, expect, it } from "vitest";
import {
  Breakdown, FRAME_CENTRE, FRAME_HOP, bareMap, ctxOf, errRate, framePosteriors, framesIn, outcomes, phoneClass, probAt,
  segmentStats, summarize,
} from "../src/breakdown.ts";

describe("phoneme classes", () => {
  it("files every ARPAbet phoneme the synth speaks in one class", () => {
    const all = "AA AE AH AO AW AY EH ER EY IH IY OW OY UH UW L M N NG R W Y DH V Z ZH B D G F S SH TH HH P T K CH JH".split(" ");
    for (const p of all) expect(phoneClass(p)).not.toBe("other");
    expect(phoneClass("EY1")).toBe("diphthong");
    expect(phoneClass("HH")).toBe("HH");
    expect(ctxOf("AW")).toBe("vowel");
    expect(ctxOf("NG")).toBe("sonorant");
    expect(ctxOf("JH")).toBe("obstruent");
  });
});

describe("outcomes", () => {
  it("labels each expected phoneme eq, sub or del, and keeps insertions apart", () => {
    // B AE1 T -> P AE T S: B substituted, S inserted
    const r = outcomes(["B", "AE1", "T"], ["P", "AE1", "T", "S"]);
    expect(r.outcomes.map((o) => o.kind)).toEqual(["sub", "eq", "eq"]);
    expect(r.outcomes[0].hyp).toBe("P");
    expect(r.insertions).toEqual(["S"]);
    const d = outcomes(["HH", "AA1", "T"], ["AA0", "T"]);
    expect(d.outcomes.map((o) => o.kind)).toEqual(["del", "eq", "eq"]);
  });

  it("takes neighbours from the expected line, with a pause where the timings leave a gap", () => {
    // N AY1 N | M AY1 N: a gap between the first N and M
    const t: [number, number][] = [[0, 10], [10, 30], [30, 40], [60, 70], [70, 90], [90, 100]];
    const r = outcomes(["N", "AY1", "N", "M", "AY1", "N"], ["N", "AY1", "N", "M", "AY1", "N"], t);
    expect(r.outcomes.map((o) => `${o.prev}>${o.next}`)).toEqual([
      "pause>vowel", "sonorant>sonorant", "vowel>pause", "pause>vowel", "sonorant>sonorant", "vowel>pause",
    ]);
    const noT = outcomes(["N", "AY1", "N", "M"], ["N", "AY1", "N", "M"]);
    expect(noT.outcomes[2].next).toBe("sonorant");
  });
});

describe("Breakdown", () => {
  it("pools PER with insertions and class error rates without them", () => {
    const b = new Breakdown();
    b.add(outcomes(["B", "AE1", "T"], ["P", "AE1", "T", "S"]));
    b.add(outcomes(["D", "AA1", "G"], ["AA1", "G"]));
    expect(b.n).toBe(6);
    expect(b.per()).toBeCloseTo(3 / 6, 10);
    const vs = b.byClass.get("voiced stop")!;
    expect([vs.n, vs.sub, vs.del]).toEqual([3, 1, 1]);
    expect(errRate(vs)).toBeCloseTo(2 / 3, 10);
    expect(vs.subs.get("P")).toBe(1);
    expect(b.byClassNext.get("voiced stop")!.get("vowel")!.n).toBe(2);
    expect(b.insertions.get("S")).toBe(1);
  });
});

describe("posteriors", () => {
  // vocab: AA0 AA1 B *mark-variant, a special token, and the blank
  const vocab = ["AA0", "AA1", "B", "B*", "<unk>", "[PAD]"];
  const BLANK = 5;
  const map = bareMap(vocab);

  it("groups stress and mark variants of a phoneme and leaves special tokens out", () => {
    expect(map.bare).toEqual(["AA", "B"]);
    expect([...map.idOf]).toEqual([0, 0, 1, 1, -1, -1]);
  });

  it("sums a phoneme's variants into one probability per frame", () => {
    const lg = new Float32Array([
      0, 0, 0, 0, 0, Math.log(5), // blank 5/10, every other token 1/10
      Math.log(4), Math.log(4), 0, 0, 0, 0, // AA0, AA1 4/12 each
    ]);
    const post = framePosteriors(lg, 2, 6, map, BLANK);
    expect(post.blank[0]).toBeCloseTo(0.5, 6);
    expect(post.probs[0 * 2 + 0]).toBeCloseTo(0.2, 6);
    expect(post.probs[0 * 2 + 1]).toBeCloseTo(0.2, 6);
    expect(post.probs[1 * 2 + 0]).toBeCloseTo(8 / 12, 6);
  });

  it("maps seconds to frame centres and interpolates between them", () => {
    const post = { frames: 3, nBare: 1, probs: new Float32Array([0, 1, 0]), blank: new Float32Array([1, 0, 1]) };
    expect(framesIn(post, 0, FRAME_CENTRE + FRAME_HOP + 1e-6)).toEqual([0, 1]);
    expect(framesIn(post, FRAME_CENTRE + 0.001, FRAME_CENTRE + 0.002)).toEqual([0]); // none inside: the nearest
    expect(probAt(post, 0, FRAME_CENTRE + FRAME_HOP / 2)).toBeCloseTo(0.5, 6);
    expect(probAt(post, -1, 0)).toBe(1);
  });

  it("reports the target, blank, peak, rival and trajectory of each segment", () => {
    // 10 frames: AA high on frames 0-3, B high on frames 6-8, blank elsewhere
    const frames = 10;
    const probs = new Float32Array(frames * 2);
    const blank = new Float32Array(frames);
    for (let f = 0; f < frames; f++) {
      if (f <= 3) { probs[f * 2] = 0.9; blank[f] = 0.1; } else if (f >= 6 && f <= 8) { probs[f * 2 + 1] = 0.8; probs[f * 2] = 0.1; blank[f] = 0.1; } else blank[f] = 1;
    }
    const post = { frames, nBare: 2, probs, blank };
    const t = (f: number) => FRAME_CENTRE + f * FRAME_HOP;
    const segs = segmentStats(post, map, ["AA", "B"], [[t(0) - 0.001, t(4) - 0.001], [t(4) - 0.001, t(10)]], ["eq", "sub"]);
    expect(segs[0].target).toBeCloseTo(0.9, 6);
    expect(segs[0].rival).toBe("B");
    expect(segs[1].target).toBeCloseTo((3 * 0.8) / 6, 6);
    expect(segs[1].blank).toBeCloseTo((2 + 0.3 + 1) / 6, 6);
    expect(segs[1].peak).toBeCloseTo(0.8, 6);
    expect(segs[1].rival).toBe("AA");
    expect(segs[1].traj).toHaveLength(5);
    const s = summarize(segs);
    expect(s.n).toBe(2);
    expect(s.heard).toBe(1);
  });
});
