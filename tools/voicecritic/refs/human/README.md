# Human reference recordings (#440)

Recordings of people reading the corpus, scored next to the synth by `tools/dev critic score`.
Everything in this directory except this file is gitignored: recordings stay on the machine that
made them.

- One directory per speaker: `refs/human/<speaker>/`.
- One WAV per corpus line, named by the line's id, the first column of
  `tools/voicecritic/corpus/{train,holdout,phonemes}.txt`: `refs/human/alex/stage2-06.wav`.
- Read the line's text (the third column for a `pair-*` phoneme line). Lines marked `-` (a
  made-up name) and the nonsense `vcv-*` / `cvc-*` lines can be skipped or read as written.
- Any sample rate, mono or stereo: the recognizer's loader resamples to 16 kHz mono.

`score` scores each speaker on the lines they recorded, and the synth on the same lines.
