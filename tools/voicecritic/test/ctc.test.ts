import { describe, expect, it } from "vitest";
import { ctcGreedyDecode, logSoftmax } from "../src/ctc.ts";

const V = 4;
const BLANK = 3;

// One frame per entry, the listed id given the highest logit.
function frames(best: number[], hi = 5, lo = 0): Float32Array {
  const out = new Float32Array(best.length * V).fill(lo);
  best.forEach((id, f) => (out[f * V + id] = hi));
  return out;
}

describe("ctcGreedyDecode", () => {
  it("collapses repeated ids and drops the blank", () => {
    const d = ctcGreedyDecode(frames([0, 0, BLANK, 1, 1, 1, BLANK, BLANK, 2]), 9, V, BLANK);
    expect(d.ids).toEqual([0, 1, 2]);
  });

  it("keeps a doubled id that a blank separates", () => {
    const d = ctcGreedyDecode(frames([1, 1, BLANK, 1, BLANK]), 5, V, BLANK);
    expect(d.ids).toEqual([1, 1]);
  });

  it("decodes all-blank and empty input to nothing", () => {
    expect(ctcGreedyDecode(frames([BLANK, BLANK]), 2, V, BLANK).ids).toEqual([]);
    expect(ctcGreedyDecode(new Float32Array(0), 0, V, BLANK).ids).toEqual([]);
  });

  it("treats id 0 as an ordinary token when it is not the blank", () => {
    expect(ctcGreedyDecode(frames([0, BLANK, 0]), 3, V, BLANK).ids).toEqual([0, 0]);
  });

  it("reports the mean log-probability of the chosen ids", () => {
    const logits = frames([2, 2]);
    const lp = logSoftmax([0, 0, 5, 0])[2];
    expect(ctcGreedyDecode(logits, 2, V, BLANK).meanLogProb).toBeCloseTo(lp, 10);
    expect(lp).toBeLessThan(0);
  });

  it("refuses logits whose length does not match frames x vocab", () => {
    expect(() => ctcGreedyDecode(new Float32Array(7), 2, V, BLANK)).toThrow();
  });
});

describe("logSoftmax", () => {
  it("is a log-distribution that keeps the order of the logits", () => {
    const lp = logSoftmax([1, 3, 2, 1000]);
    const sum = Array.from(lp).reduce((a, x) => a + Math.exp(x), 0);
    expect(sum).toBeCloseTo(1, 12);
    expect(lp[3]).toBeCloseTo(0, 12);
    expect(lp[1]).toBeGreaterThan(lp[2]);
  });
});
