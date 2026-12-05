# Voice tuning run `r1` (#440)

A candidate for review, not an adopted change: nothing under `assets/` was written. Listen to it in
speechtune before adopting it (see the end of this report).

- status: ended with --final
- objective: weighted stress-stripped PER of train and the phoneme set (phoneme set weight 0.5) + lambda x drift; lambda = 0.005
- drift (sum over parameters of (move / half the bounds' width)^2): 2.0980, a penalty of 1.05 PER points
- proposals 243, accepted 14; evaluations: 243 subset, 47 full, 5 holdout; 4690 lines recognized
- rejected because of the drift penalty (PER improved, objective did not): 10
- wall time 72.4 min over 10 invocation(s); seed 440

## Phoneme error rate (stress stripped)

| set | lines | phonemes | shipped | candidate | change (points) |
|---|---|---|---|---|---|
| train | 42 | 1509 | 67.3% | 62.4% | -4.9 |
| phonemes | 20 | 461 | 75.7% | 72.9% | -2.8 |
| train + phonemes (weighted) | | | 68.4% | 63.8% | -4.6 |
| **holdout** (never used to accept) | 40 | 1502 | 65.2% | 63.1% | -2.1 |

Reference voice (flite `rms`) on the lines it can read, next to the synth on the same lines:

| set | lines | phonemes | rms | synth shipped | synth candidate |
|---|---|---|---|---|---|
| train | 29 | 932 | 17.3% | 66.6% | 62.4% |
| phonemes | 9 | 257 | 35.0% | 65.8% | 62.6% |
| holdout | 26 | 789 | 21.0% | 66.2% | 63.0% |

## Holdout over the run

| accepted steps | proposals | holdout PER |
|---|---|---|
| 0 | 0 | 65.2% (980/1502) |
| 2 | 2 | 65.4% (983/1502) |
| 5 | 20 | 64.0% (962/1502) |
| 10 | 100 | 63.0% (946/1502) |
| 14 | 243 | 63.1% (948/1502) |

## Per phoneme, train + phoneme set (error rate: substitutions and misses)

| phoneme | count | before | after | change (points) |
|---|---|---|---|---|
| Y | 20 | 90.0% | 60.0% | -30.0 |
| UW | 31 | 87.1% | 58.1% | -29.0 |
| M | 45 | 60.0% | 33.3% | -26.7 |
| W | 26 | 88.5% | 65.4% | -23.1 |
| NG | 26 | 69.2% | 50.0% | -19.2 |
| EH | 42 | 54.8% | 42.9% | -11.9 |
| K | 86 | 72.1% | 60.5% | -11.6 |
| AY | 35 | 71.4% | 60.0% | -11.4 |
| UH | 9 | 88.9% | 77.8% | -11.1 |
| IH | 94 | 37.2% | 27.7% | -9.6 |
| EY | 32 | 90.6% | 81.3% | -9.4 |
| IY | 86 | 84.9% | 76.7% | -8.1 |
| N | 116 | 63.8% | 57.8% | -6.0 |
| S | 89 | 27.0% | 21.3% | -5.6 |
| Z | 67 | 73.1% | 68.7% | -4.5 |
| ER | 46 | 71.7% | 67.4% | -4.3 |
| L | 76 | 50.0% | 46.1% | -3.9 |
| AE | 55 | 58.2% | 54.5% | -3.6 |
| V | 28 | 71.4% | 67.9% | -3.6 |
| OW | 38 | 81.6% | 78.9% | -2.6 |
| B | 47 | 97.9% | 95.7% | -2.1 |
| R | 94 | 93.6% | 92.6% | -1.1 |
| AH | 175 | 41.1% | 40.6% | -0.6 |
| AO | 34 | 61.8% | 61.8% | 0.0 |
| AW | 11 | 81.8% | 81.8% | 0.0 |
| CH | 9 | 100.0% | 100.0% | 0.0 |
| D | 81 | 86.4% | 86.4% | 0.0 |
| DH | 56 | 82.1% | 82.1% | 0.0 |
| G | 24 | 91.7% | 91.7% | 0.0 |
| HH | 20 | 100.0% | 100.0% | 0.0 |
| JH | 11 | 100.0% | 100.0% | 0.0 |
| OY | 6 | 100.0% | 100.0% | 0.0 |
| ZH | 7 | 100.0% | 100.0% | 0.0 |
| AA | 91 | 91.2% | 92.3% | +1.1 |
| F | 44 | 13.6% | 15.9% | +2.3 |
| T | 124 | 32.3% | 34.7% | +2.4 |
| P | 57 | 86.0% | 89.5% | +3.5 |
| TH | 10 | 70.0% | 80.0% | +10.0 |
| SH | 22 | 68.2% | 90.9% | +22.7 |

## Per phoneme, holdout

| phoneme | count | before | after | change (points) |
|---|---|---|---|---|
| M | 34 | 52.9% | 23.5% | -29.4 |
| UH | 5 | 80.0% | 60.0% | -20.0 |
| W | 26 | 84.6% | 65.4% | -19.2 |
| F | 24 | 20.8% | 4.2% | -16.7 |
| ER | 44 | 95.5% | 81.8% | -13.6 |
| R | 80 | 98.8% | 88.8% | -10.0 |
| Y | 11 | 72.7% | 63.6% | -9.1 |
| DH | 46 | 93.5% | 84.8% | -8.7 |
| IY | 36 | 80.6% | 72.2% | -8.3 |
| V | 28 | 60.7% | 53.6% | -7.1 |
| T | 85 | 30.6% | 23.5% | -7.1 |
| P | 35 | 88.6% | 82.9% | -5.7 |
| IH | 86 | 27.9% | 23.3% | -4.7 |
| AY | 23 | 69.6% | 65.2% | -4.3 |
| G | 23 | 82.6% | 78.3% | -4.3 |
| N | 109 | 62.4% | 58.7% | -3.7 |
| EY | 28 | 89.3% | 85.7% | -3.6 |
| AO | 31 | 45.2% | 41.9% | -3.2 |
| AA | 35 | 97.1% | 97.1% | 0.0 |
| CH | 3 | 100.0% | 100.0% | 0.0 |
| HH | 18 | 100.0% | 100.0% | 0.0 |
| JH | 5 | 100.0% | 100.0% | 0.0 |
| K | 62 | 56.5% | 56.5% | 0.0 |
| OY | 2 | 100.0% | 100.0% | 0.0 |
| TH | 6 | 100.0% | 100.0% | 0.0 |
| AH | 165 | 43.0% | 43.6% | +0.6 |
| OW | 39 | 69.2% | 71.8% | +2.6 |
| AE | 30 | 73.3% | 76.7% | +3.3 |
| B | 24 | 91.7% | 95.8% | +4.2 |
| SH | 20 | 70.0% | 75.0% | +5.0 |
| S | 74 | 14.9% | 20.3% | +5.4 |
| UW | 18 | 77.8% | 83.3% | +5.6 |
| D | 68 | 77.9% | 83.8% | +5.9 |
| EH | 29 | 34.5% | 41.4% | +6.9 |
| L | 69 | 52.2% | 59.4% | +7.2 |
| Z | 62 | 67.7% | 75.8% | +8.1 |
| NG | 12 | 41.7% | 50.0% | +8.3 |
| AW | 7 | 71.4% | 100.0% | +28.6 |

## Top confusions, train + phoneme set

| # | before | after |
|---|---|---|
| 1 | AA -> AH (38) | AA -> AH (34) |
| 2 | N -> M (33) | N -> M (28) |
| 3 | R -> (missed) (22) | Z -> S (22) |
| 4 | Z -> S (19) | R -> (missed) (21) |
| 5 | K -> T (17) | K -> T (17) |
| 6 | B -> W (16) | AH -> (missed) (16) |
| 7 | HH -> F (15) | IY -> IH (16) |
| 8 | AA -> (missed) (14) | AE -> EH (13) |
| 9 | AE -> EH (14) | B -> W (13) |
| 10 | DH -> F (14) | DH -> S (13) |
| 11 | IY -> IH (14) | P -> T (13) |
| 12 | N -> (missed) (14) | AA -> (missed) (12) |

## Top confusions, holdout

| # | before | after |
|---|---|---|
| 1 | N -> M (33) | N -> M (28) |
| 2 | AA -> AH (23) | AA -> AH (23) |
| 3 | R -> (missed) (19) | R -> (missed) (21) |
| 4 | Z -> S (19) | Z -> S (20) |
| 5 | DH -> F (18) | K -> T (16) |
| 6 | R -> AH (16) | AH -> (missed) (14) |
| 7 | AH -> (missed) (14) | R -> AH (13) |
| 8 | ER -> AH (13) | ER -> AH (12) |
| 9 | K -> T (13) | HH -> F (12) |
| 10 | HH -> F (12) | D -> (missed) (11) |
| 11 | N -> (missed) (11) | L -> (missed) (11) |
| 12 | R -> ER (11) | DH -> (missed) (10) |

## Changed parameters (15 of 180)

| file | key | shipped | candidate | change | bounds |
|---|---|---|---|---|---|
| speech_formants.ini | table.q2 | 12 | 16.5 | +37.5% | 6 to 18 |
| speech_formants.ini | nasal_lowpass | 0.0755 | 0.053 | -29.8% | 0.0377 to 0.1132 |
| speech_formants.ini | table.q1 | 9 | 7.5 | -16.7% | 4.5 to 13.5 |
| speech_formants.ini | dur.voiceless_fricative | 6174 | 5276 | -14.5% | 4322 to 8026 |
| speech_formants.ini | W.f2 | 610 | 680 | +11.5% | 500 to 763 |
| speech_formants.ini | R.f2 | 1350 | 1200 | -11.1% | 1013 to 1688 |
| speech_formants.ini | AE.f1 | 660 | 710 | +7.6% | 495 to 825 |
| speech_formants.ini | glide | 1323 | 1230 | -7.0% | 662 to 1985 |
| speech_formants.ini | DH.f1 | 300 | 320 | +6.7% | 225 to 375 |
| speech_formants.ini | HH.hp | 0.958 | 0.919 | -4.1% | 0.758 to 0.99 |
| speech_formants.ini | AH.f2 | 1190 | 1230 | +3.4% | 893 to 1488 |
| speech_formants.ini | M.f3 | 2200 | 2140 | -2.7% | 1760 to 2640 |
| speech_formants.ini | DH.hp | 0.843 | 0.823 | -2.4% | 0.643 to 0.943 |
| speech_formants.ini | EH.f1 | 530 | 525 | -0.9% | 398 to 663 |
| speech_formants.ini | N.f3 | 2300 | 2310 | +0.4% | 1840 to 2760 |

## Accepted steps

| proposal | kind | target | changes | objective | weighted PER |
|---|---|---|---|---|---|
| 1 | global | global | glide 1323 -> 1292; table.q2 12 -> 13.5 | 0.6804 | 68.0% |
| 2 | repeat | glide table.q2 | glide 1292 -> 1261; table.q2 13.5 -> 15 | 0.6788 | 67.7% |
| 3 | repeat | glide table.q2 | glide 1261 -> 1230; table.q2 15 -> 16.5 | 0.6752 | 67.2% |
| 8 | confusion | HH->F | dur.voiceless_fricative 6174 -> 5276; HH.hp 0.958 -> 0.919 | 0.6715 | 66.7% |
| 20 | phone | AH | AH.f2 1190 -> 1210 | 0.6687 | 66.4% |
| 21 | repeat | AH.f2 | AH.f2 1210 -> 1230 | 0.6670 | 66.2% |
| 26 | phone | DH | DH.hp 0.843 -> 0.823; DH.f1 300 -> 320 | 0.6649 | 66.0% |
| 85 | phone | R | R.f2 1350 -> 1270 | 0.6643 | 65.9% |
| 95 | confusion | N->M | M.f3 2200 -> 2140 | 0.6621 | 65.7% |
| 100 | global | global | table.q1 9 -> 7.5 | 0.6572 | 65.1% |
| 110 | phone | R | R.f2 1270 -> 1200 | 0.6550 | 64.8% |
| 152 | confusion | AE->EH | AE.f1 660 -> 710; EH.f1 530 -> 525 | 0.6532 | 64.6% |
| 160 | confusion | B->W | W.f2 610 -> 680 | 0.6529 | 64.4% |
| 188 | phone | N | N.f3 2300 -> 2310; nasal_lowpass 0.0755 -> 0.053 | 0.6486 | 63.8% |

## Audition

```bash
tools/dev speechtune --formants builds/voicecritic/tune/r1/speech_formants.ini
```

A toggles between the shipped tables and this candidate; the line re-renders at once.
