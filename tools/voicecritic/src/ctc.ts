// CTC greedy decoding of a recognizer's per-frame logits (#440).
//
// The model emits raw logits, frame-major: frames x vocabSize. Each frame is log-softmaxed,
// its best id taken, runs of the same id collapsed to one, and the blank id dropped.

export interface Decoded {
  ids: number[];
  // Mean log-probability of the chosen id over all frames, a rough confidence.
  meanLogProb: number;
}

export function logSoftmax(row: ArrayLike<number>): Float64Array {
  let max = -Infinity;
  for (let i = 0; i < row.length; i++) if (row[i] > max) max = row[i];
  let sum = 0;
  for (let i = 0; i < row.length; i++) sum += Math.exp(row[i] - max);
  const lse = max + Math.log(sum);
  const out = new Float64Array(row.length);
  for (let i = 0; i < row.length; i++) out[i] = row[i] - lse;
  return out;
}

export function ctcGreedyDecode(
  logits: ArrayLike<number>,
  frames: number,
  vocabSize: number,
  blankId: number,
): Decoded {
  if (logits.length !== frames * vocabSize) {
    throw new Error(`logits length ${logits.length} is not ${frames} frames x ${vocabSize}`);
  }
  const ids: number[] = [];
  let prev = -1;
  let total = 0;
  const row = new Float64Array(vocabSize);
  for (let f = 0; f < frames; f++) {
    for (let v = 0; v < vocabSize; v++) row[v] = logits[f * vocabSize + v];
    const lp = logSoftmax(row);
    let best = 0;
    for (let v = 1; v < vocabSize; v++) if (lp[v] > lp[best]) best = v;
    total += lp[best];
    if (best !== prev && best !== blankId) ids.push(best);
    prev = best;
  }
  return { ids, meanLogProb: frames > 0 ? total / frames : 0 };
}
