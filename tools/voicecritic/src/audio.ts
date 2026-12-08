// Audio in for the recognizer: any WAV, resampled by ffmpeg to 16 kHz mono float32, then
// normalised to zero mean and unit variance (what wav2vec2 was trained on; without it the
// model still runs but every output degrades).
import { execFileSync } from "node:child_process";

export const MODEL_RATE = 16000;

export function loadPcm16k(path: string): Float32Array {
  const buf = execFileSync(
    "ffmpeg",
    ["-v", "error", "-nostdin", "-i", path, "-ac", "1", "-ar", String(MODEL_RATE), "-f", "f32le", "-"],
    { maxBuffer: 1 << 28, stdio: ["ignore", "pipe", "pipe"] },
  );
  return new Float32Array(buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength));
}

export function normalize(x: Float32Array): Float32Array {
  let mean = 0;
  for (const v of x) mean += v;
  mean /= x.length || 1;
  let varSum = 0;
  for (const v of x) varSum += (v - mean) * (v - mean);
  const std = Math.sqrt(varSum / (x.length || 1));
  const out = new Float32Array(x.length);
  for (let i = 0; i < x.length; i++) out[i] = (x[i] - mean) / (std + 1e-7);
  return out;
}
