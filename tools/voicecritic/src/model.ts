// The phoneme recognizer: asingingbird/buddy-pronunciation-onnx en/v1 (fetch-model.sh), a
// wav2vec2 CTC model over 125 ARPAbet tokens (vowels with and without stress digits).
import { readFileSync } from "node:fs";
import { join } from "node:path";
import ort from "onnxruntime-node";
import { loadPcm16k, normalize } from "./audio.ts";
import { ctcGreedyDecode } from "./ctc.ts";

export interface Recognizer {
  session: ort.InferenceSession;
  vocab: string[];
  blankId: number;
  inputName: string;
  outputName: string;
}

export interface Recognized {
  // Every decoded token, as the model spelled it
  tokens: string[];
  // Only phonemes: special tokens dropped, the "*" mispronunciation mark stripped
  phonemes: string[];
  frames: number;
  meanLogProb: number;
}

export function modelDir(): string {
  const dir = process.env.VOICECRITIC_MODEL_DIR;
  if (!dir) throw new Error("VOICECRITIC_MODEL_DIR is not set (run through tools/dev critic)");
  return dir;
}

export async function loadRecognizer(dir = modelDir()): Promise<Recognizer> {
  const byToken = JSON.parse(readFileSync(join(dir, "vocab.json"), "utf8")) as Record<string, number>;
  const vocab: string[] = [];
  for (const [tok, id] of Object.entries(byToken)) vocab[id] = tok;
  // The CTC blank is the tokenizer's pad token (pad_token_id 124 in the original
  // model's config.json), not id 0, which is the space token.
  const blankId = byToken["[PAD]"];
  if (blankId === undefined) throw new Error("vocab.json has no [PAD] token");
  const session = await ort.InferenceSession.create(join(dir, "model.int8.onnx"), {
    intraOpNumThreads: Math.max(1, Math.floor(Number(process.env.VOICECRITIC_THREADS ?? 3))),
  });
  return { session, vocab, blankId, inputName: session.inputNames[0], outputName: session.outputNames[0] };
}

export function isPhoneme(tok: string): boolean {
  return /^[A-Z]+[0-2]?\*?$/.test(tok);
}

export function cleanTokens(tokens: string[]): string[] {
  return tokens.filter(isPhoneme).map((t) => t.replace("*", ""));
}

export interface Logits {
  data: Float32Array; // frames x vocabSize, frame-major, raw (not softmaxed)
  frames: number;
  vocabSize: number;
}

/** The model's raw per-frame logits for 16 kHz audio (one frame per 20 ms). */
export async function logitsPcm(r: Recognizer, pcm16k: Float32Array): Promise<Logits> {
  const x = normalize(pcm16k);
  const out = await r.session.run({ [r.inputName]: new ort.Tensor("float32", x, [1, x.length]) });
  const logits = out[r.outputName];
  const [, frames, vocabSize] = logits.dims;
  return { data: logits.data as Float32Array, frames, vocabSize };
}

export function decodeLogits(r: Recognizer, l: Logits): Recognized {
  const dec = ctcGreedyDecode(l.data, l.frames, l.vocabSize, r.blankId);
  const tokens = dec.ids.map((id) => r.vocab[id] ?? `<${id}>`);
  return { tokens, phonemes: cleanTokens(tokens), frames: l.frames, meanLogProb: dec.meanLogProb };
}

export async function recognizePcm(r: Recognizer, pcm16k: Float32Array): Promise<Recognized> {
  return decodeLogits(r, await logitsPcm(r, pcm16k));
}

export async function recognizeFile(r: Recognizer, path: string): Promise<Recognized> {
  return recognizePcm(r, loadPcm16k(path));
}
