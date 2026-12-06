# Why the synth is hard to recognize: phase 1 diagnosis (#447)

Phase 1 of the plan on #447: E0 (instrumentation and baseline breakdown), E1 (sweep of the existing
switches) and E3-A2 (dev-only consonant-source prototypes). E2 (LPC resynthesis), E3-A1 (formant
transitions) and E3-A3 (continuous pitch) were out of scope. The shipped voice is unchanged: every
prototype is off by default and `tests/audio_rate_test.bas` passes with its hashes as they were.

All numbers below are the critic's output on master's voice (tuned r1, #449) at the NORMAL preset,
stress-stripped, on the three corpus sets (train 1509, holdout 1502, phonemes 461 phonemes). The
recognizer is a proxy (see "Caveats").

## How to reproduce

```bash
tools/dev critic eval builds/voicecritic/eval447/base --refs          # baseline + rms reference
tools/dev critic eval builds/voicecritic/eval447/<name> --prosody tools/voicecritic/experiments/447/<name>.ini
tools/dev critic eval builds/voicecritic/eval447/glide-0 --formants tools/voicecritic/experiments/447/glide-0.formants.ini
tools/dev critic compare builds/voicecritic/eval447/base builds/voicecritic/eval447/<name>... [--phones HH,B,...]
```

`eval` renders with `voicerender --timings` and writes `diagnosis.md` (the full breakdown) and
`summary.json` per configuration. About 2 minutes per configuration on 3 CPUs.

## E0: where the errors are (baseline)

### Pooled

| set | lines | phonemes | synth PER | rms lines | rms PER | synth PER on those lines |
|---|---|---|---|---|---|---|
| train | 42 | 1509 | 65.0% | 29 | 17.3% | 65.9% |
| holdout | 40 | 1502 | 64.8% | 26 | 21.0% | 65.1% |
| phonemes | 20 | 461 | 77.4% | 9 | 35.0% | 66.9% |
| all | 102 | 3472 | 66.6% | 64 | 21.1% | 65.7% |

### By class (all sets; synth vs rms on the lines rms reads)

| class | n | synth err | sub | del | top substitutes | synth err (rms lines) | rms err | rms sub | rms del |
|---|---|---|---|---|---|---|---|---|---|
| vowel | 1142 | 58.3% | 592 | 74 | AH 129, T 46, IH 45, EH 36 | 53.6% (614) | 27.9% (614) | 137 | 34 |
| diphthong | 221 | 67.0% | 144 | 4 | AH 22, IH 18, AO 11, UW 11 | 60.7% (135) | 19.3% (135) | 23 | 3 |
| nasal | 342 | 60.2% | 176 | 30 | M 91, L 15, N 9, D 8 | 64.9% (211) | 8.1% (211) | 16 | 1 |
| liquid/glide | 402 | 70.1% | 243 | 39 | AH 52, L 24, M 21, Y 17 | 67.8% (236) | 19.9% (236) | 25 | 22 |
| voiced stop | 267 | 86.9% | 195 | 37 | M 31, AH 16, N 16, T 16 | 87.8% (148) | 18.9% (148) | 26 | 2 |
| voiceless stop | 449 | 50.3% | 200 | 26 | T 60, S 16, AH 15, K 15 | 50.5% (277) | 6.1% (277) | 16 | 1 |
| voiced fricative | 294 | 79.3% | 213 | 20 | S 61, F 53, TH 14, IH 12 | 78.8% (156) | 14.7% (156) | 20 | 3 |
| voiceless fricative | 289 | 31.5% | 79 | 12 | P 10, AH 9, Z 8, F 6 | 34.0% (162) | 8.6% (162) | 11 | 3 |
| affricate | 28 | 100.0% | 27 | 1 | T 10, P 4, IH 3, EH 2 | 100.0% (18) | 5.6% (18) | 1 | 0 |
| HH | 38 | 100.0% | 35 | 3 | F 26, AH 1, AY 1, EH 1 | 100.0% (21) | 28.6% (21) | 4 | 2 |
| all | 3472 | 61.9% | 1904 | 246 | insertions: 161 | 60.4% (1978) | 17.7% (1978) | 279 | 71 |

The gap to rms on the same lines is 845 substitutions and deletions (60.4% vs 17.7% of 1978
phonemes). Split by class (synth errors minus rms errors on those lines): vowels and diphthongs 214
(25%), nasals and liquids/glides 233 (28%), stops 225 (27%), fricatives 141 (17%), affricates and HH 32
(4%). So consonant classes are about three quarters of the gap, but vowels and sonorants together are
over half of it: neither "consonants only" nor "vowels only" explains it.

**Substitution vs deletion.** Errors are overwhelmingly substitutions (1904 vs 246 deletions). Every
class has a dominant wrong substitute rather than going missing: N->M (78 of N's errors), B->W (16),
D->M/N/T, P->T (26), K->T (34), Z->S (42), DH->F (30), V->F (16), HH->F (26), CH/JH->T, AA->AH (71 of
126), IY->IH (30), ER->AH (28), R->AH/L/Y/ER. A wrong cue, not a missing segment.

Worst phonemes (all sets): HH, JH, CH, OY, ZH 100%; R 98.3% (rms 36.8%); AA 95.2% (rms 65.9%); B 88.7%
(rms 10.0%); D 87.2% (18.2%); P 87.0% (14.1%); V 83.9% (15.4%); G 83.0%; IY 82.0% (16.7%); DH 80.4%
(0.0%); N 72.0% (7.8%). Best: F 13.2%, M 22.8%, S 26.4%, T 29.7%, W 34.6%, IH 36.7%.

### By neighbour (synth, all sets)

A pause is a gap in the timings (a word or clause break) or the line's edge.

| class | next: vowel | sonorant | obstruent | pause |
|---|---|---|---|---|
| vowel | 89.3% (28) | 52.6% (388) | 61.0% (477) | 58.6% (249) |
| nasal | 45.7% (105) | 75.0% (4) | 68.6% (121) | 64.3% (112) |
| liquid/glide | 65.5% (278) | 100.0% (3) | 87.5% (48) | 75.3% (73) |
| voiced stop | 82.0% (122) | 97.8% (45) | 93.3% (15) | 87.1% (85) |
| voiceless stop | 60.2% (211) | 78.6% (42) | 17.1% (41) | 38.1% (155) |
| voiceless fricative | 33.8% (148) | 19.4% (36) | 20.4% (49) | 42.9% (56) |

Voiceless stops before a vowel (60.2%) do far worse than before an obstruent (17.1%) or a pause (38.1%):
where a natural stop is easiest (released into a vowel), the synth's release into the vowel is where it
fails. Nasals do best before a vowel (45.7%), where a transition exists. The full tables, the previous
neighbour too, are in `builds/voicecritic/eval447/base/diagnosis.md`.

### Recognizer posteriors over the synth's segments

From the synth's own boundaries (`voicerender --timings`) and the recognizer's 20 ms frames. `peak`: the
expected phoneme's highest probability from 30 ms before to 30 ms after its segment; `heard`: share of
segments whose peak passes 0.5; trajectory at -30 ms / onset / middle / offset / +30 ms.

| class | n | target | blank | peak | heard | trajectory | top rivals | heard when right | heard when wrong |
|---|---|---|---|---|---|---|---|---|---|
| vowel | 1142 | 0.14 | 0.69 | 0.39 | 39.1% | 0.01 / 0.26 / 0.13 / 0.04 / 0.00 | AH 254, L 102, DH 94 | 85.7% | 5.9% |
| diphthong | 221 | 0.06 | 0.75 | 0.29 | 29.4% | 0.01 / 0.22 / 0.00 / 0.00 / 0.00 | AH 36, IH 28, EH 18 | 84.9% | 2.0% |
| nasal | 342 | 0.09 | 0.75 | 0.37 | 38.6% | 0.00 / 0.04 / 0.14 / 0.10 / 0.00 | M 181, N 63, D 22 | 93.4% | 2.4% |
| liquid/glide | 402 | 0.08 | 0.74 | 0.33 | 32.3% | 0.03 / 0.03 / 0.04 / 0.18 / 0.00 | AH 142, L 47, N 45 | 97.5% | 4.6% |
| voiced stop | 267 | 0.04 | 0.68 | 0.12 | 10.9% | 0.00 / 0.01 / 0.07 / 0.06 / 0.00 | AH 35, N 31, Y 31 | 80.0% | 0.4% |
| voiceless stop | 449 | 0.18 | 0.64 | 0.46 | 47.7% | 0.00 / 0.02 / 0.26 / 0.26 / 0.00 | T 122, D 96, G 43 | 93.7% | 2.2% |
| voiced fricative | 294 | 0.05 | 0.75 | 0.20 | 19.4% | 0.00 / 0.00 / 0.04 / 0.11 / 0.00 | S 115, F 77, TH 33 | 90.2% | 0.9% |
| voiceless fricative | 289 | 0.15 | 0.77 | 0.64 | 67.5% | 0.00 / 0.00 / 0.04 / 0.39 / 0.01 | TH 95, Z 31, T 28 | 93.4% | 11.0% |
| affricate | 28 | 0.00 | 0.74 | 0.01 | 0.0% | 0.00 / 0.00 / 0.00 / 0.00 / 0.00 | T 16, P 8, CH 1 | - | 0.0% |
| HH | 38 | 0.00 | 0.80 | 0.00 | 0.0% | 0.00 / 0.00 / 0.00 / 0.00 / 0.00 | F 36, S 1, T 1 | - | 0.0% |

- **Errors are not near misses.** When a phoneme is wrong, its own probability almost never passes 0.5
  anywhere near its segment (0-11% of wrong segments, against 80-98% of right ones). The cue is absent,
  not narrowly outvoted, so decoding tweaks cannot help; only the signal can.
- **The recognizer reads identity at the C-V boundary.** Consonants peak in their last sixth (offset),
  vowels in their first sixth (onset); 30 ms into a neighbour the probability is gone. The boundary is
  where the synth only crossfades.
- **Some sounds never appear at all.** HH, CH, JH, ZH, OY have a peak of 0.00-0.01: the recognizer never
  considers them. R peaks at 0.05 (heard 1.1%), AA at 0.07 (3.2%).

### Formant tracks: dropped

The plan asked, if practical, for LPC formant tracks of the worst phonemes, synth vs rms. They were left
out of this phase: comparing tracks around boundaries needs rms's boundaries, which is E2's forced
aligner, and CTC greedy peaks are only good to about 20 ms, the scale of the transitions being measured.
A version without alignment would not have been trustworthy. The vowel results above make the
comparison worth doing; it is folded into #454.

## E1: the existing switches

Pooled PER (%) and the change in points from the baseline; signal: holdout changed by 3 points or more.

| config | train | Δ | holdout | Δ | phonemes | Δ | all | Δ | signal |
|---|---|---|---|---|---|---|---|---|---|
| base | 65.0 |  | 64.8 |  | 77.4 |  | 66.6 |  | base |
| no-glides | 65.7 | +0.7 | 65.5 | +0.7 | 73.1 | -4.3 | 66.6 | +0.0 |  |
| no-bursts | 66.9 | +1.9 | 67.5 | +2.7 | 80.3 | +2.8 | 69.0 | +2.4 |  |
| no-fricatives | 66.4 | +1.4 | 64.6 | -0.2 | 79.4 | +2.0 | 67.3 | +0.8 |  |
| no-nasals-liquids | 64.3 | -0.7 | 63.9 | -0.9 | 80.0 | +2.6 | 66.2 | -0.3 |  |
| no-bright-tables | 64.1 | -0.9 | 63.6 | -1.2 | 79.2 | +1.7 | 65.9 | -0.7 |  |
| intonation | 62.4 | -2.6 | 63.1 | -1.7 | 72.9 | -4.6 | 64.1 | -2.4 |  |
| glide-pitch | 69.7 | +4.7 | 65.1 | +0.3 | 80.3 | +2.8 | 69.1 | +2.6 |  |
| glide-0 | 63.9 | -1.1 | 62.5 | -2.3 | 74.2 | -3.3 | 64.7 | -1.9 |  |
| glide-2x | 68.5 | +3.5 | 67.7 | +2.9 | 82.4 | +5.0 | 70.0 | +3.5 |  |
| glide-3x | 68.5 | +3.5 | 67.7 | +2.9 | 82.4 | +5.0 | 70.0 | +3.5 |  |

Change per class (points), pooled over every set:

| config | vowel | diphthong | nasal | liquid/glide | voiced stop | voiceless stop | voiced fricative | voiceless fricative | affricate | HH |
|---|---|---|---|---|---|---|---|---|---|---|
| base | 58.3 (1142) | 67.0 (221) | 60.2 (342) | 70.1 (402) | 86.9 (267) | 50.3 (449) | 79.3 (294) | 31.5 (289) | 100.0 (28) | 100.0 (38) |
| no-glides | -4.7 | -1.8 | -6.7 | +5.0 | -2.2 | +7.6 | +2.0 | +4.5 | +0.0 | +0.0 |
| no-bursts | +0.6 | +3.6 | +1.8 | -0.5 | +7.5 | +9.8 | +0.0 | +0.7 | +0.0 | +0.0 |
| no-fricatives | -2.0 | -3.6 | +0.9 | -2.0 | -2.6 | +0.7 | +1.4 | +22.5 | +0.0 | +0.0 |
| no-nasals-liquids | -0.6 | +3.6 | -5.3 | +0.7 | -4.9 | +0.9 | -1.4 | +0.7 | +0.0 | +0.0 |
| no-bright-tables | -1.5 | -1.4 | -4.7 | -3.2 | -0.7 | +0.4 | -1.0 | -1.7 | +0.0 | +0.0 |
| intonation | -3.5 | +9.0 | -9.6 | +1.2 | +1.1 | +0.9 | -4.8 | +0.0 | +0.0 | +0.0 |
| glide-pitch | -0.4 | +7.7 | -5.8 | +4.2 | -3.7 | +2.9 | +2.4 | +5.2 | +0.0 | +0.0 |
| glide-0 | -5.1 | -3.2 | -12.0 | +1.5 | +1.5 | +9.4 | -1.7 | +4.2 | +0.0 | +0.0 |
| glide-2x | +3.1 | +8.6 | -1.8 | +1.2 | -3.0 | +3.6 | +4.1 | +1.4 | +0.0 | +0.0 |
| glide-3x | +3.1 | +8.6 | -1.8 | +1.2 | -3.0 | +3.6 | +4.1 | +1.4 | +0.0 | +0.0 |

- **No switch moves holdout by 3 points.** `feature_bursts` earns its keep (off: +2.7 holdout, +9.8
  voiceless stops); `feature_fricatives` too, for its own class (off: +22.5 voiceless fricatives), with a
  net near 0. `feature_nasals_liquids` and `feature_bright_tables` are about neutral or slightly
  negative for the recognizer (-0.9 and -1.2 holdout when off), within noise.
- **The crossfade is a trade, not a cue.** With the glide at 0 (glides still on, so no level notch),
  vowels improve by 5.1 points and nasals by 12.0, while voiceless stops get 9.4 points worse; turning
  glides off entirely gives the same pattern and a net 0.0. Doubling the glide is 3.5 points worse.
  The crossfade toward an obstruent's locus is what tells P/T/K apart, and the same crossfade smears
  vowels and nasals (two half-height envelopes read as a central vowel: AH is the top vowel substitute).
  How long the crossfade is does not help; what it is would have to change.
- **glide-2x and glide-3x are the same render.** All 42 train WAVs are byte-identical: the glide is
  capped at half the phoneme, and at 2x it already reaches that cap everywhere. At the shipped value an
  unstressed vowel (about 2070 samples at NORMAL, half 1035 < 1230) is already nothing but a glide in and a
  glide out.
- **Pitch is not the lever.** Phrase intonation on: -1.7 holdout, -2.4 over all sets (vowels -3.5, nasals
  -9.6, diphthongs +9.0). Sliding pitch across glides: +0.3 holdout, +2.6 overall. Neither is a signal.

## E3-A2: consonant-source prototypes

Dev-only switches in `src/audio/speech.bas` (`proto_*` in `speech.ini`, off when missing; rows in
`tools/speechtune`):

- `proto_hh_vowel`: HH is white noise through three resonators at the next sound's F1-F3 (a whispered
  vowel) instead of high-passed noise.
- `proto_bdg_release` (with bursts): after the release, B/D/G's buzz and level glide from the stop's
  locus table straight into the next sound's table and level; the next sound then starts at its own
  table without a second glide. No locus steady state.
- `proto_aspiration_vowel` (with bursts): P/T/K's aspiration after the burst goes through the next
  sound's F1-F3 resonators instead of a high-pass.
- `proto_nasal_place` (with nasals): N and NG's murmur low-pass at about four times the cutoff, keeping
  more of N's F2 (the N->M confusion).

| config | train | Δ | holdout | Δ | phonemes | Δ | all | Δ | signal |
|---|---|---|---|---|---|---|---|---|---|
| base | 65.0 |  | 64.8 |  | 77.4 |  | 66.6 |  | base |
| proto-hh | 64.6 | -0.4 | 64.4 | -0.4 | 77.9 | +0.4 | 66.3 | -0.3 |  |
| proto-bdg | 62.6 | -2.5 | 62.1 | -2.7 | 76.8 | -0.7 | 64.2 | -2.3 |  |
| proto-asp | 63.8 | -1.2 | 62.8 | -2.0 | 77.4 | +0.0 | 65.2 | -1.4 |  |
| proto-nas | 65.7 | +0.7 | 66.4 | +1.6 | 79.6 | +2.2 | 67.9 | +1.3 |  |
| proto-all | 62.6 | -2.4 | 60.4 | -4.4 | 78.7 | +1.3 | 63.8 | -2.8 | better |
| proto-consonants | 60.1 | -4.9 | 58.7 | -6.1 | 76.8 | -0.7 | 61.7 | -4.8 | better |

(`proto-consonants` is HH + B/D/G + aspiration, without the nasal prototype.)

Change per class (points), pooled over every set; then holdout only:

| config | vowel | diphthong | nasal | liquid/glide | voiced stop | voiceless stop | voiced fricative | voiceless fricative | affricate | HH |
|---|---|---|---|---|---|---|---|---|---|---|
| proto-hh | -0.9 | +3.6 | -0.6 | -0.7 | -0.7 | +0.9 | +1.0 | +1.4 | +0.0 | -26.3 |
| proto-bdg | -1.5 | +0.0 | -0.6 | -1.7 | -10.1 | +0.4 | -1.0 | -2.1 | +0.0 | +0.0 |
| proto-asp | -1.8 | +5.4 | +0.6 | -1.2 | +0.0 | -9.1 | -4.1 | -1.4 | +0.0 | +0.0 |
| proto-nas | +0.5 | +3.2 | +7.0 | -1.7 | -0.7 | +2.0 | +1.0 | +2.1 | +0.0 | +0.0 |
| proto-consonants | -4.1 | +1.8 | -3.5 | -3.7 | -11.2 | -9.8 | -4.4 | -1.0 | +0.0 | -28.9 |
| proto-consonants (holdout) | -6.3 | +1.0 | -3.9 | -2.7 | -13.0 | -12.1 | -6.6 | -2.4 | +0.0 | -44.4 |

Per phoneme (points, all sets; base row: rate and count):

| config | HH | B | D | G | P | T | K | N | NG | M |
|---|---|---|---|---|---|---|---|---|---|---|
| base | 100.0 (38) | 88.7 (71) | 87.2 (149) | 83.0 (47) | 87.0 (92) | 29.7 (209) | 56.8 (148) | 72.0 (225) | 68.4 (38) | 22.8 (79) |
| proto-hh | -26.3 | +0.0 | -2.0 | +2.1 | +0.0 | +1.4 | +0.7 | -0.9 | +5.3 | -2.5 |
| proto-bdg | +0.0 | -31.0 | -6.7 | +10.6 | +2.2 | -0.5 | +0.7 | -0.4 | +2.6 | -2.5 |
| proto-asp | +0.0 | +4.2 | -2.0 | +0.0 | -42.4 | +1.4 | -3.4 | -0.4 | +2.6 | +2.5 |
| proto-nas | +0.0 | +1.4 | -2.7 | +2.1 | +2.2 | +1.4 | +2.7 | +7.6 | -2.6 | +10.1 |
| proto-consonants | -28.9 | -31.0 | -10.7 | +17.0 | -43.5 | -1.4 | -0.7 | -6.2 | +7.9 | -1.3 |

- Each consonant prototype fixes its target: HH 100% -> 73.7% (no longer heard as F; now mostly as P,
  13 times), its posterior peak 0.00 -> 0.25; B 88.7% -> 57.7% (B->W 16 -> 5), B's peak 0.10 -> 0.39; P
  87.0% -> 44.6%, P's peak 0.09 -> 0.46. G gets worse under the B/D/G prototype (+10.6 alone, +17.0
  combined): its velar locus (F2 2200 Hz) glided into back vowels is not a G.
- Singly none reaches the 3-point holdout threshold (HH is 38 tokens; B and P are 71 and 92). Together
  (`proto-consonants`) they do: -6.1 on holdout, -4.8 over all sets, and the vowels next to them improve
  too (-4.1, holdout -6.3), as the recognizer stops absorbing the consonants into the vowel.
- The nasal prototype is a negative result: N gets worse (72.0% -> 79.6%, N->M 78 -> 96) and M too. The
  murmur is not where the recognizer finds N's place; it has to come from the transition into the vowel.

## What this means for each candidate

- **(a) Blending / transitions.** Strongest evidence. The crossfade is a trade between stop place (+9.4
  points worse without it) and vowel/nasal identity (5-12 points better without it); its length only
  hurts; the recognizer reads identity at the C-V boundary; N->M cannot be fixed in the murmur; and the
  one prototype that turns a static locus into a movement (B/D/G release) fixes B by 31 points. Real
  formant movement could keep the stop cue without the smear.
- **(b) Consonant sources.** Clear, cheap wins for HH, B/D and P (combined -6.1 holdout), and clear
  remaining gaps with no prototype yet: voiced fricatives (79.3%: Z->S, DH->F, V->F) and CH/JH (100%,
  never considered). The sources are worth fixing whatever happens to transitions.
- **(c) Pitch.** Not worth building now: intonation on and glide pitch move holdout by -1.7 and +0.3,
  under the threshold, with mixed class effects. E3-A3 (continuous pitch) is not recommended.
- **(d) Rewrite (continuous resonator synth).** Not warranted by this data alone. The consonant fixes
  worked inside the wavetable design, and the transition problem has a wavetable answer to try first
  (A1). Whether A1 can deliver what a resonator synth would is the question A1 answers; E2 (#454) would
  give the ceiling. Vowels remain unexplained: they are 25% of the gap and only about 5 points of their 30
  come from the crossfade, so #454's formant comparison should run before any rewrite decision.

## Recommendation

1. **Build E3-A1 (formant-interpolated transitions, 5 pts) next: yes** (#452). It is the only candidate
   aimed at the largest share of the gap (vowels, nasals, liquids, and stop place together), and E1 shows
   the current crossfade cannot be tuned into it.
2. **Adopt the HH, B/D/G and aspiration prototypes as default: not yet.** They are a signal (-6.1 on
   holdout together), but G regresses, HH is now heard as P, and no one has listened to them. #453
   covers listening in `tools/dev speechtune`, the G and HH fixes, and adoption with new hashes. Keep
   `proto_nasal_place` off (negative result).
3. **Voiced fricatives and affricates** (#455): sources in the same prototype pattern.
4. **Vowel identity** (#454): LPC formant tracks and forced alignment (E2), to explain AA->AH, IY->IH,
   ER->AH before deciding anything about a rewrite.

## Caveats

- The recognizer is a wav2vec2 model fine-tuned for mispronunciation detection, a proxy for listeners.
  Every prototype has to be heard before adoption; a gain only the recognizer hears is not adopted.
- Counts are small per phoneme (HH 38, G 47, CH/JH 12 and 16); decisions above use classes and the
  pre-set 3-point holdout threshold (binomial standard error about 1.3 points on 1500 phonemes).
- The rms comparison uses only the lines rms reads (64 of 102); nonsense VCV/CVC lines are synth-only.
- The trajectory positions come from the synth's exact boundaries and a 20 ms frame grid; a frame's
  centre is taken at 12.5 ms into its 25 ms window. Positions within a segment are good to about 10 ms.
