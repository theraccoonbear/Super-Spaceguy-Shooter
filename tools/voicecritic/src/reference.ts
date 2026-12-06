// reference.ts -- render the reference voices for a rendered set (#440): every manifest line with
// text to read (nonsense lines have none) spoken by ffmpeg's flite filter into
// <dir>/ref/<voice>/<id>.wav, at the voice's own rate (kal 8 kHz, the others 16 kHz; the
// recognizer's loader resamples to 16 kHz). Generated, never committed. gate.ts scores them.
// Usage (through tools/dev): tools/dev critic refs <dir> [voice,...]   (default: REFERENCE_VOICE)
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { readManifest } from "./score.ts";

/** The standing reference: the flite voice with the lowest PER on the corpus (see README.md). */
export const REFERENCE_VOICE = "rms";
export const FLITE_VOICES = ["kal", "kal16", "awb", "rms", "slt"];

const dir = process.argv[2];
if (!dir) {
  console.error("usage: reference.ts <dir with manifest.tsv> [voice,...]");
  process.exit(1);
}
const voices = (process.argv[3] || REFERENCE_VOICE).split(",");
for (const v of voices) {
  if (!FLITE_VOICES.includes(v)) {
    console.error(`reference.ts: ${v} is not one of ${FLITE_VOICES.join(" ")}`);
    process.exit(1);
  }
}
const rows = readManifest(dir).filter((r) => r.say !== "");
const tmp = mkdtempSync(join(tmpdir(), "voicecritic-"));
try {
  for (const v of voices) {
    const out = join(dir, "ref", v);
    mkdirSync(out, { recursive: true });
    for (const row of rows) {
      const txt = join(tmp, "line.txt");
      writeFileSync(txt, row.say + "\n");
      execFileSync("ffmpeg", ["-v", "error", "-nostdin", "-y", "-f", "lavfi", "-i", `flite=textfile=${txt}:voice=${v}`, join(out, `${row.id}.wav`)], {
        stdio: ["ignore", "ignore", "inherit"],
      });
    }
    console.log(`${v}: ${rows.length} lines -> ${out}`);
  }
} finally {
  rmSync(tmp, { recursive: true, force: true });
}
