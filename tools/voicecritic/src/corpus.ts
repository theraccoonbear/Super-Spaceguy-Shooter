// corpus.ts -- the critic's corpus (#440): sentences of the game's spoken text chosen by length and
// phoneme coverage, split into an equally long train and holdout set, plus a phoneme-level set.
// Pure functions; make-corpus.ts reads the repo files and writes tools/voicecritic/corpus/.
//
// The text side follows tools/bake_speech_dict (gamevalues.ini {{token}} substitution, voice=0
// crawl blocks left out, ~X colour codes stripped) and the word side follows SPK_Say in
// src/audio/speech.bas (punctuation breaks, possessive 's and the -S / -IES plural fallbacks),
// so the phonemes counted here are the ones the synth queues.

export const PHONEMES = [
  "AA", "AE", "AH", "AO", "AW", "AY", "EH", "ER", "EY", "IH", "IY", "OW", "OY", "UH", "UW",
  "L", "M", "N", "NG", "R", "W", "Y", "DH", "V", "Z", "ZH", "B", "D", "G", "F", "S", "SH", "TH",
  "HH", "P", "T", "K", "CH", "JH",
] as const;

export type Dict = Map<string, string[]>;

/** key=value lines; ; comments and blank lines skipped (CFG_Parse$ and the bake's reader). */
export function parseIni(src: string): Map<string, string> {
  const out = new Map<string, string>();
  for (const raw of src.split(/\r?\n/)) {
    const l = raw.trim();
    if (l === "" || l.startsWith(";")) continue;
    const e = l.indexOf("=");
    if (e > 0) out.set(l.slice(0, e), l.slice(e + 1));
  }
  return out;
}

/** "WORD  PH1 PH2 ..." lines (cmudict, speech_dict.txt, custom_words.txt); # comments, WORD(n) variants skipped. */
export function parseDict(src: string): Dict {
  const out: Dict = new Map();
  for (const raw of src.split(/\r?\n/)) {
    const l = raw.trim();
    if (l === "" || l.startsWith("#") || l.startsWith(";;;")) continue;
    const [w, ...ph] = l.split(/\s+/);
    if (w.includes("(") || ph.length === 0 || out.has(w)) continue;
    out.set(w, ph);
  }
  return out;
}

/** CRAWL txt=<block> keys marked voice=0 in sequence.txt: never narrated. */
export function unvoicedBlocks(sequence: string): Set<string> {
  const out = new Set<string>();
  for (const l of sequence.split(/\r?\n/)) {
    const f = l.trim().split(/\s+/);
    if (f[0] !== "CRAWL" || !f.includes("voice=0")) continue;
    for (const x of f) if (x.startsWith("txt=")) out.add(x.slice(4));
  }
  return out;
}

export interface Block {
  name: string;
  lines: string[];
}

/** gametext.txt as blocks of rendered lines: tokens substituted, colour codes stripped, unvoiced blocks left out. */
export function renderGameText(text: string, values: Map<string, string>, skip: Set<string>): Block[] {
  const blocks: Block[] = [];
  let cur: Block | null = null;
  for (const raw of text.split(/\r?\n/)) {
    const m = /^\[BLOCK:([^\]]*)\]/.exec(raw);
    if (m) {
      cur = skip.has(m[1]) ? null : { name: m[1], lines: [] };
      if (cur) blocks.push(cur);
      continue;
    }
    if (!cur) continue;
    let l = raw.replace(/\{\{([^}]*)\}\}/g, (all, k: string) => values.get(k) ?? all);
    l = l.replace(/~[0-9A-Fa-f]/g, "").trim();
    if (l !== "") cur.lines.push(l);
  }
  return blocks;
}

/** A line's sentences, each with its closing punctuation ("..." kept whole). */
export function splitSentences(line: string): string[] {
  return (line.match(/[^.!?]+(?:\.\.\.|[.!?])?/g) ?? []).map((s) => s.trim()).filter((s) => /[A-Za-z]/.test(s));
}

/** The words SPK_Say looks up, upper case, each with whether a possessive 's followed it. */
export function sayWords(text: string): { word: string; poss: boolean }[] {
  let pre = "";
  const isL = (c: string | undefined) => c !== undefined && /^[A-Za-z]$/.test(c);
  for (let i = 0; i < text.length; ) {
    if (text.startsWith("...", i)) { pre += " "; i += 3; }
    else if (".!?,;:".includes(text[i])) { pre += " "; i += 1; }
    else if (text[i] === "'" && (text[i + 1] === "s" || text[i + 1] === "S")) {
      if (i > 0 && isL(text[i - 1]) && !isL(text[i + 2])) pre += " POSSZ ";
      i += 2;
    } else if (text[i] === "'") i += 1;
    else if (text[i] === "&") { pre += " AND "; i += 1; }
    else { pre += text[i]; i += 1; }
  }
  const out: { word: string; poss: boolean }[] = [];
  for (const w of pre.toUpperCase().replace(/[^A-Z ]/g, " ").split(/\s+/)) {
    if (w === "") continue;
    if (w === "POSSZ") {
      if (out.length > 0) out[out.length - 1].poss = true;
      continue;
    }
    out.push({ word: w, poss: false });
  }
  return out;
}

const SIBILANT = new Set(["S", "Z", "SH", "ZH", "CH", "JH"]);
const VOICELESS = new Set(["P", "T", "K", "F", "TH", "HH"]);

/** SPK_AppendSuffix: the plural / possessive -S by the stem's last phoneme. */
export function suffix(last: string): string[] {
  const b = last.replace(/[0-9]$/, "");
  if (SIBILANT.has(b)) return ["IH0", "Z"];
  if (VOICELESS.has(b)) return ["S"];
  return ["Z"];
}

/** A word's phonemes as SPK_Say finds them, or null when it would be spelled out letter by letter. */
export function wordPhones(word: string, poss: boolean, dict: Dict): string[] | null {
  let ph = dict.get(word);
  if (!ph && word.length > 1 && word.endsWith("S")) {
    const stem = dict.get(word.slice(0, -1));
    if (stem) ph = [...stem, ...suffix(stem[stem.length - 1])];
  }
  if (!ph && word.length > 3 && word.endsWith("IES")) {
    const stem = dict.get(word.slice(0, -3) + "Y");
    if (stem) ph = [...stem, "Z"];
  }
  if (!ph) return null;
  return poss ? [...ph, ...suffix(ph[ph.length - 1])] : [...ph];
}

export const stripStress = (p: string) => p.replace(/[0-9]$/, "");
export const isVowel = (p: string) => /[0-9]$/.test(p);

export interface Candidate {
  id: string;
  text: string;
  phones: string[]; // with stress digits, pauses left out
  words: number;
  multi: number; // words of two or more syllables
  custom: boolean; // has a made-up word (custom_words.txt) a reference voice would not know
  score: number;
}

/** A sentence as a candidate, or null if a word is unknown (it would be spelled out) or the text has digits. */
export function candidate(id: string, text: string, dict: Dict, custom: Set<string>): Candidate | null {
  if (/[0-9]/.test(text)) return null;
  const phones: string[] = [];
  let multi = 0;
  let made = false;
  const ws = sayWords(text);
  for (const w of ws) {
    if (custom.has(w.word)) made = true;
    const ph = wordPhones(w.word, w.poss, dict);
    if (!ph) return null;
    if (ph.filter(isVowel).length >= 2) multi++;
    phones.push(...ph);
  }
  return { id, text, phones, words: ws.length, multi, custom: made, score: phones.length + 4 * multi };
}

export type Counts = Map<string, number>;

export function countPhones(lines: { phones: string[] }[]): Counts {
  const c: Counts = new Map(PHONEMES.map((p) => [p, 0]));
  for (const l of lines) for (const p of l.phones) c.set(stripStress(p), (c.get(stripStress(p)) ?? 0) + 1);
  return c;
}

export interface SelectOptions {
  perSplit: number; // phonemes each split should reach
  minCount: number; // each phoneme at least this often per split, as far as the pool allows
  minWords: number;
  maxPhones: number; // longer sentences are left out
}

export interface Split {
  lines: Candidate[];
  total: number;
  counts: Counts;
}

function deficitGain(s: Split, c: Candidate, min: number): number {
  const add = countPhones([c]);
  let g = 0;
  for (const [p, n] of add) g += Math.min(n, Math.max(0, min - (s.counts.get(p) ?? 0)));
  return g;
}

/**
 * Deterministic greedy selection: the lighter split (fewer phonemes; train on a tie) takes the
 * candidate that most reduces its phoneme-coverage deficit, then the highest score (long, many
 * multi-syllable words), then the lowest id. A split is done once it has perSplit phonemes and no
 * candidate left would add coverage it lacks.
 */
export function selectSplits(all: Candidate[], o: SelectOptions): [Split, Split] {
  const pool = all
    .filter((c) => c.words >= o.minWords && c.phones.length <= o.maxPhones)
    .sort((a, b) => b.score - a.score || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  const sp: [Split, Split] = [
    { lines: [], total: 0, counts: countPhones([]) },
    { lines: [], total: 0, counts: countPhones([]) },
  ];
  const done = [false, false];
  while (pool.length > 0 && !(done[0] && done[1])) {
    let k = sp[1].total < sp[0].total ? 1 : 0;
    if (done[k]) k = 1 - k;
    const s = sp[k];
    let best = -1;
    let bestGain = -1;
    for (let i = 0; i < pool.length; i++) {
      const g = deficitGain(s, pool[i], o.minCount);
      if (g > bestGain) {
        best = i;
        bestGain = g;
      }
    }
    if (s.total >= o.perSplit && bestGain <= 0) {
      done[k] = true;
      continue;
    }
    const c = pool.splice(best, 1)[0];
    s.lines.push(c);
    s.total += c.phones.length;
    for (const [p, n] of countPhones([c])) s.counts.set(p, (s.counts.get(p) ?? 0) + n);
  }
  return sp;
}

export interface PhonemeLine {
  id: string;
  phones: string; // SPK_SayPhones syntax, without the leading /
  say: string; // text for reference voices; "" for nonsense
}

/** Words read aloud as a list: "/B IH1 T , | B EH1 T ." and "bit, bet." */
export function wordList(id: string, words: string[], dict: Dict): PhonemeLine {
  const ph = words.map((w) => {
    const p = dict.get(w.toUpperCase());
    if (!p) throw new Error(`${w} is not in the dictionary`);
    return p.join(" ");
  });
  return { id, phones: ph.join(" , | ") + " .", say: words.join(", ") + "." };
}

/** Nonsense strings, one per frame consonant: "/AA1 N AA0 , | AA1 M AA0 ." (VCV) or CVC "/N IY1 N". */
export function nonsense(id: string, frame: "vcv" | "cvc", vowel: string, cons: string[]): PhonemeLine {
  const items = cons.map((c) => (frame === "vcv" ? `${vowel}1 ${c} ${vowel}0` : `${c} ${vowel}1 ${c}`));
  return { id, phones: items.join(" , | ") + " .", say: "" };
}

/** The phoneme-level set: minimal pairs for the confusions the gate found, and nonsense strings. */
export const MINIMAL_PAIRS: [string, string[]][] = [
  ["n-m", ["nine", "mine", "knee", "me", "net", "met", "sun", "sum"]],
  ["d-l-n", ["dime", "lime", "nine", "dead", "led", "Ned", "day", "lay", "nay"]],
  ["z-s", ["zip", "sip", "zoo", "sue", "buzz", "bus", "lazy", "lacy"]],
  ["b-p", ["bat", "pat", "bin", "pin", "cab", "cap", "robe", "rope"]],
  ["sh-k-ch", ["ship", "kip", "chip", "shoe", "coo", "chew", "sheep", "keep", "cheap"]],
  ["p-f", ["pan", "fan", "pine", "fine", "cup", "cuff", "pool", "fool"]],
  ["ih-eh-ae", ["bit", "bet", "bat", "pin", "pen", "pan", "sit", "set", "sat"]],
  ["aa-ah", ["cot", "cut", "hot", "hut", "dock", "duck", "shot", "shut"]],
  ["rare", ["measure", "vision", "beige", "boy", "coin", "toy", "book", "foot", "pull", "should", "dog", "law", "hall", "cow", "now", "bird", "boat", "thin", "this", "judge", "young", "ring"]],
];

export function phonemeSet(dict: Dict): PhonemeLine[] {
  const out = MINIMAL_PAIRS.map(([k, ws]) => wordList(`pair-${k}`, ws, dict));
  const consonants = PHONEMES.slice(15).filter((p) => p !== "NG" && p !== "HH" && p !== "W" && p !== "Y");
  const groups: [string, string[]][] = [
    ["nasal-liquid", ["M", "N", "NG", "L", "R", "W", "Y"]],
    ["stop", ["B", "D", "G", "P", "T", "K"]],
    ["fricative", ["F", "V", "TH", "DH", "S", "Z", "SH", "ZH", "HH"]],
    ["affricate", ["CH", "JH"]],
  ];
  for (const [g, cs] of groups) out.push(nonsense(`vcv-${g}`, "vcv", "AA", cs));
  for (const [g, cs] of groups) out.push(nonsense(`vcv-${g}-iy`, "vcv", "IY", cs));
  const chunks = [consonants.slice(0, 7), consonants.slice(7, 14), consonants.slice(14)];
  chunks.forEach((cs, i) => out.push(nonsense(`cvc-${i + 1}`, "cvc", "AE", cs)));
  return out;
}
