# Voice critic (#440)

An offline critic for the formant speech synth (`src/audio/speech.bas`): render lines with the
real synth, transcribe them to phonemes with an offline recognizer, and score the phoneme error
rate (PER) against the phonemes the synth meant to say. Phase 1 is the measurement only; later
phases add synth parameters as data and an optimizer.

```bash
tools/dev critic gate                       # build tools/voicerender.bas, render gate-lines.txt, score it
tools/dev critic score <dir>                # score WAVs + manifest.tsv already in <dir>
tools/dev critic recognize <wav>...         # recognized ARPAbet per file, JSON
tools/dev critic test                       # typecheck + Vitest
tools/dev critic --image                    # rebuild the critic image
```

- **Rendering** is QB64: `tools/voicerender.bas <lines.txt> <outdir>` writes `line_NN.wav`
  (16-bit mono at the synth's `SAMPLE_RATE`, shipped `speech.ini`, NORMAL preset, seeded) and
  `manifest.tsv` (wav, text, the ARPAbet phonemes read back from the synth's phoneme queue).
- **Recognizing and scoring** is TypeScript run by Node 24 directly (type stripping, no build
  step). It lives here, not in `server/`, so the Cloudflare Worker's dependencies, tests and
  deploy stay untouched.
- **Image**: `tools/container/Containerfile.critic`, the dev image plus Node.js (checksum-pinned
  tarball). CI and the other `tools/dev` commands keep using the plain dev image.
- **Model**: `asingingbird/buddy-pronunciation-onnx` `en/v1/model.int8.onnx` (Apache-2.0), an int8
  ONNX export of `nrshoudi/speech_ocean_wav2vec_mdd` (wav2vec2 XLSR-53, CTC, 125 ARPAbet tokens
  with stress digits). `fetch-model.sh` downloads it at a pinned revision, checks its sha256, and
  keeps it in `~/.cache/sss/voicecritic` (`SSS_CRITIC_CACHE`), shared by every worktree. Never
  committed.
- **Decode**: ffmpeg resamples to 16 kHz mono float32, normalised to zero mean and unit variance;
  input `input_values` [1, samples], output `logits` [1, frames, 125]; per frame log-softmax and
  argmax, repeats collapsed, the CTC blank dropped. The blank is `[PAD]` (id 124, the original
  model's `pad_token_id`), not id 0 (the space token) as the model card's snippet suggests.
  Special tokens are dropped and the `*` mispronunciation mark is stripped.
