// recognize.ts -- WAV paths in, recognized ARPAbet phonemes per file out, as JSON (#440).
// Usage (through tools/dev): tools/dev critic recognize <wav>...
import { performance } from "node:perf_hooks";
import { loadRecognizer, recognizeFile } from "./model.ts";

const files = process.argv.slice(2);
if (files.length === 0) {
  console.error("usage: recognize.ts <wav>...");
  process.exit(1);
}
const t0 = performance.now();
const r = await loadRecognizer();
const loadMs = performance.now() - t0;
const results = [];
for (const file of files) {
  const t = performance.now();
  const rec = await recognizeFile(r, file);
  results.push({ file, phonemes: rec.phonemes.join(" "), tokens: rec.tokens.join(" "), ms: Math.round(performance.now() - t) });
}
console.log(JSON.stringify({ modelLoadMs: Math.round(loadMs), results }, null, 2));
