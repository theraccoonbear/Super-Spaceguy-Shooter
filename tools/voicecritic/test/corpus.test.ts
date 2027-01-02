import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import {
  candidate, countPhones, parseDict, phonemeSet, PHONEMES, renderGameText, sayWords, selectSplits, splitSentences,
  suffix, unvoicedBlocks, wordPhones, type Candidate,
} from "../src/corpus.ts";
import { buildCandidates, OPTIONS } from "../src/make-corpus.ts";

const dict = parseDict(`
# comment
CAT  K AE1 T
CAT(1)  K AA1 T
BOSS  B AO1 S
DOG  D AO1 G
CITY  S IH1 T IY0
GROTUK  G R OW1 T AH0 K
`);

describe("text the way SPK_Say reads it", () => {
  it("substitutes tokens, strips colour codes and leaves unvoiced blocks out", () => {
    const blocks = renderGameText(
      "[BLOCK:a]\n~4{{emperor}}~6 rose.\n\n[BLOCK:credits]\nNot spoken.\n",
      new Map([["emperor", "Grotuk"]]),
      unvoicedBlocks("    CRAWL txt=credits mus=crawl voice=0\n    CRAWL txt=a mus=crawl\n"),
    );
    expect(blocks).toEqual([{ name: "a", lines: ["Grotuk rose."] }]);
  });

  it("splits sentences and keeps an ellipsis whole", () => {
    expect(splitSentences("Far away... The end! Is it? yes")).toEqual(["Far away...", "The end!", "Is it?", "yes"]);
  });

  it("drops punctuation and apostrophes, marks a possessive 's", () => {
    expect(sayWords("The boss's cat, don't.")).toEqual([
      { word: "THE", poss: false },
      { word: "BOSS", poss: true },
      { word: "CAT", poss: false },
      { word: "DONT", poss: false },
    ]);
  });

  it("reads an & as AND", () => {
    expect(sayWords("SAN-SAN & THE PADS").map((w) => w.word)).toEqual(["SAN", "SAN", "AND", "THE", "PADS"]);
  });

  it("adds -S by the stem's last phoneme, and finds plural stems", () => {
    expect(suffix("S")).toEqual(["IH0", "Z"]);
    expect(suffix("T")).toEqual(["S"]);
    expect(suffix("IY0")).toEqual(["Z"]);
    expect(wordPhones("CATS", false, dict)).toEqual(["K", "AE1", "T", "S"]);
    expect(wordPhones("DOGS", false, dict)).toEqual(["D", "AO1", "G", "Z"]);
    expect(wordPhones("CITIES", false, dict)).toEqual(["S", "IH1", "T", "IY0", "Z"]);
    expect(wordPhones("BOSS", true, dict)).toEqual(["B", "AO1", "S", "IH0", "Z"]);
    expect(wordPhones("ZEBRA", false, dict)).toBeNull();
  });

  it("refuses sentences with unknown words or digits, and flags made-up names", () => {
    const custom = new Set(["GROTUK"]);
    expect(candidate("x", "The cat", dict, custom)).toBeNull(); // THE is not in this dictionary
    expect(candidate("x", "Grotuk cat", dict, custom)?.custom).toBe(true);
    expect(candidate("x", "Cat 3", dict, custom)).toBeNull();
    const c = candidate("x", "City cats, dog.", dict, custom);
    expect(c?.phones).toEqual(["S", "IH1", "T", "IY0", "K", "AE1", "T", "S", "D", "AO1", "G"]);
    expect(c?.multi).toBe(1);
    expect(c?.custom).toBe(false);
  });
});

function fake(id: string, phones: string[]): Candidate {
  return { id, text: id, phones, words: 5, multi: 0, custom: false, score: phones.length };
}

describe("selection", () => {
  const pool = [
    fake("a", Array(40).fill("AA1")),
    fake("b", Array(38).fill("IY1")),
    fake("c", [...Array(10).fill("T"), "ZH"]),
    fake("d", [...Array(10).fill("K"), "ZH"]),
    fake("e", Array(20).fill("S")),
    fake("f", Array(20).fill("N")),
  ];
  const o = { perSplit: 40, minCount: 1, minWords: 1, maxPhones: 100 };

  it("is deterministic and does not depend on the input order", () => {
    const one = selectSplits(pool, o).map((s) => s.lines.map((l) => l.id));
    const two = selectSplits([...pool].reverse(), o).map((s) => s.lines.map((l) => l.id));
    expect(one).toEqual(two);
  });

  it("puts a rare phoneme in both splits", () => {
    const [tr, ho] = selectSplits(pool, o);
    expect(tr.counts.get("ZH")).toBe(1);
    expect(ho.counts.get("ZH")).toBe(1);
    expect(new Set([...tr.lines, ...ho.lines].map((l) => l.id)).size).toBe(tr.lines.length + ho.lines.length);
  });

  it("fills the lighter split first, so the two end within a line of each other", () => {
    const [tr, ho] = selectSplits(pool, o);
    expect(Math.abs(tr.total - ho.total)).toBeLessThanOrEqual(40);
    expect(tr.total).toBeGreaterThanOrEqual(40);
    expect(ho.total).toBeGreaterThanOrEqual(40);
  });
});

describe("the committed corpus", () => {
  const pool = buildCandidates().filter((c) => c.words >= OPTIONS.minWords && c.phones.length <= OPTIONS.maxPhones);
  const [train, holdout] = selectSplits(pool, OPTIONS);

  it("has equally long splits of the target size", () => {
    expect(train.total).toBeGreaterThanOrEqual(OPTIONS.perSplit);
    expect(holdout.total).toBeGreaterThanOrEqual(OPTIONS.perSplit);
    expect(Math.abs(train.total - holdout.total)).toBeLessThanOrEqual(OPTIONS.maxPhones);
  });

  it("covers every phoneme in both splits, as far as the game text has lines with it", () => {
    for (const p of PHONEMES) {
      const lines = pool.filter((c) => c.phones.some((x) => x.replace(/[0-9]$/, "") === p)).length;
      const want = Math.min(OPTIONS.minCount, Math.floor(lines / 2));
      expect(train.counts.get(p), `train ${p}`).toBeGreaterThanOrEqual(want);
      expect(holdout.counts.get(p), `holdout ${p}`).toBeGreaterThanOrEqual(want);
    }
  });

});

describe("phoneme set", () => {
  const cmu = parseDict(readFileSync(fileURLToPath(new URL("../../../assets/cmudict-0.txt", import.meta.url)), "utf8"));
  const set = phonemeSet(cmu);

  it("finds every minimal-pair word in cmudict and covers all 39 phonemes", () => {
    const tokens = set.flatMap((p) => p.phones.split(/\s+/).filter((t) => /^[A-Z]+[0-9]?$/.test(t)));
    const counts = countPhones([{ phones: tokens }]);
    for (const p of PHONEMES) expect(counts.get(p), p).toBeGreaterThan(0);
  });

  it("writes word lists and nonsense strings in SPK_SayPhones syntax", () => {
    const pair = set.find((p) => p.id === "pair-n-m")!;
    expect(pair.phones.startsWith("N AY1 N , | M AY1 N , |")).toBe(true);
    expect(pair.say.startsWith("nine, mine, ")).toBe(true);
    const vcv = set.find((p) => p.id === "vcv-stop")!;
    expect(vcv.phones).toBe("AA1 B AA0 , | AA1 D AA0 , | AA1 G AA0 , | AA1 P AA0 , | AA1 T AA0 , | AA1 K AA0 .");
    expect(vcv.say).toBe("");
  });
});
