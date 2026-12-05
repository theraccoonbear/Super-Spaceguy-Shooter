// Phoneme error rate: Levenshtein distance over phoneme tokens divided by the expected
// length, with the alignment kept so substitutions can be counted as confusions.

export type EditOp =
  | { op: "eq"; ref: string; hyp: string }
  | { op: "sub"; ref: string; hyp: string }
  | { op: "del"; ref: string }
  | { op: "ins"; hyp: string };

export function align(ref: string[], hyp: string[]): { distance: number; ops: EditOp[] } {
  const n = ref.length;
  const m = hyp.length;
  const d: number[][] = Array.from({ length: n + 1 }, (_, i) => {
    const r = new Array<number>(m + 1).fill(0);
    r[0] = i;
    return r;
  });
  for (let j = 0; j <= m; j++) d[0][j] = j;
  for (let i = 1; i <= n; i++) {
    for (let j = 1; j <= m; j++) {
      const c = ref[i - 1] === hyp[j - 1] ? 0 : 1;
      d[i][j] = Math.min(d[i - 1][j - 1] + c, d[i - 1][j] + 1, d[i][j - 1] + 1);
    }
  }
  const ops: EditOp[] = [];
  let i = n;
  let j = m;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0 && d[i][j] === d[i - 1][j - 1] + (ref[i - 1] === hyp[j - 1] ? 0 : 1)) {
      ops.push(ref[i - 1] === hyp[j - 1] ? { op: "eq", ref: ref[i - 1], hyp: hyp[j - 1] } : { op: "sub", ref: ref[i - 1], hyp: hyp[j - 1] });
      i--;
      j--;
    } else if (i > 0 && d[i][j] === d[i - 1][j] + 1) {
      ops.push({ op: "del", ref: ref[i - 1] });
      i--;
    } else {
      ops.push({ op: "ins", hyp: hyp[j - 1] });
      j--;
    }
  }
  ops.reverse();
  return { distance: d[n][m], ops };
}

export function per(ref: string[], hyp: string[]): number {
  return ref.length === 0 ? (hyp.length === 0 ? 0 : 1) : align(ref, hyp).distance / ref.length;
}

export function stripStress(tokens: string[]): string[] {
  return tokens.map((t) => t.replace(/[0-9]$/, ""));
}
