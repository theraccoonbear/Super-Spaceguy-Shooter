// tune-state.ts -- the tuner's checkpoint (#440): everything a run needs to carry on where it
// stopped, in builds/voicecritic/tune/<run>/state.json. Written after every proposal (atomically:
// a temp file renamed over the old one), so a resumed run makes the same proposals in the same
// order as one that never stopped.
import { existsSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import type { Values } from "./params.ts";
import type { Change, Config, SearchState, TuneLine } from "./search.ts";

export const STATE_VERSION = 1;

export interface HoldoutPoint {
  accepted: number; // accepted steps when it was scored
  proposals: number;
  per: number; // stress-stripped pooled PER
  err: number;
  n: number;
}

export interface Step {
  n: number; // proposal number
  kind: string;
  target: string;
  changes: Change[];
  objective: number;
  per: number; // weighted PER without the penalty
  drift: number;
}

export interface RefScore {
  set: string;
  lines: number;
  phonemes: number;
  per: number;
  synthStart: number; // the shipped synth on the same lines
  ids: string[];
}

export interface TuneState {
  version: number;
  run: string;
  config: Config;
  lines: TuneLine[]; // train, phonemes and holdout, with the phonemes the synth queued
  values: Values; // the current (best) candidate
  search: SearchState;
  start: Record<string, string>; // recognized phonemes per line id for the shipped values (all sets)
  current: Record<string, string>; // the same for the current values (train and phonemes)
  holdoutNow: Record<string, string>; // the holdout for valuesAtHoldout
  valuesAtHoldout: Values | null;
  holdout: HoldoutPoint[];
  reference: RefScore[];
  objective: number;
  steps: Step[];
  counts: {
    proposals: number; accepted: number; subsetEvals: number; fullEvals: number; holdoutEvals: number;
    linesRecognized: number; rejectStreak: number;
    rejectedByPenalty: number; // per improved but the drift penalty outweighed it
  };
  timing: { wallMs: number; fullMs: number; holdoutMs: number; invocations: number };
  done: string; // "" while running; why it stopped otherwise
}

export function saveState(path: string, s: TuneState): void {
  const tmp = `${path}.tmp`;
  writeFileSync(tmp, JSON.stringify(s, null, 1));
  renameSync(tmp, path);
}

export function loadState(path: string): TuneState | null {
  if (!existsSync(path)) return null;
  const s = JSON.parse(readFileSync(path, "utf8")) as TuneState;
  if (s.version !== STATE_VERSION) throw new Error(`${path}: state version ${s.version}, expected ${STATE_VERSION}`);
  return s;
}
