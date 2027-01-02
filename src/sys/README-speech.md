# Speech synthesizer (`src/audio/speech.bas`)

## What problem it solves

The game narrates its crawl text and in-flight callouts out loud, with zero audio assets and zero external TTS dependency. Everything is synthesized sample-by-sample at runtime from phoneme data, the same way `music.bas` and `snd.bas` synthesize music and sound effects instead of playing files.

## Pipeline overview

```
assets/gametext.txt + gamevalues.ini   (source text, with {{token}} substitution)
              │
              ▼  tools/bake_speech_dict  (build-time, not runtime)
assets/speech_dict.txt                 (word → ARPAbet phoneme entries actually used)
              │
              ▼  $EMBED + SPK_LoadDict  (startup)
in-memory dictionary (binary search)
              │
              ▼  SPK_Say(text$)          (runtime, called with in-game text)
phoneme queue (spkPhones/spkStress arrays)
              │
              ▼  SPK_Advance             (called once per audio sample from SPK_Fill)
formant-synthesized waveform sample
```

### Build-time: baking the dictionary (`tools/bake_speech_dict`)

`speech_dict.txt` isn't hand-written. It's generated from whatever words actually appear in the game's text, so the embedded dictionary stays small instead of shipping the entire ~130k-word CMU dictionary:

1. Renders `assets/gametext.txt` with `assets/gamevalues.ini` token substitution applied (the same substitution `GTEXT_Render$` does at runtime), so tokens like `{{emperor}}` resolve to their actual value before word extraction.
2. Strips block tags, `~XX` color codes, and applies the same contraction pre-pass `SPK_Say` uses at runtime (strip possessive `'s`, strip bare apostrophes). This has to match exactly, or a word baked one way won't match how `SPK_Say` looks it up at runtime.
3. Extracts every resulting word, looks each up in `assets/cmudict-0.txt` (the CMU Pronouncing Dictionary, ARPAbet format), and additionally tries a plural stem (`-S` / `-IES`) for words not found directly. The baked entry is the *stem's* pronunciation, since `SPK_Say`'s runtime plural fallback (below) needs the stem present.
4. Merges in `assets/custom_words.txt`, hand-written entries (in the same `WORD PH1 PH2 ...` format) for words the CMU dictionary doesn't have, mostly this game's invented proper nouns (`AIGASOL`, `THERACCOONBEAR`, etc).
5. **Fails the build** if any word has no pronunciation entry at all (not in CMU dict, no plural-stem match, no custom entry). This is what catches a newly-added line of dialogue with an unpronounceable made-up word before it ships.

Run it whenever `assets/gametext.txt` or `assets/gamevalues.ini` changes:

```bash
bash tools/bake_speech_dict
```

CI's `dict-check` job re-runs this and fails if `assets/speech_dict.txt` is stale. Commit the regenerated file.

### Startup: loading the dictionary

`speech_dict.txt` is embedded (`$EMBED:'assets/speech_dict.txt':'SPEECHDICT'`) and parsed by `SPK_LoadDict` into parallel arrays, sorted alphabetically by word (required, since `SPK_DictFind` binary-searches them).

### Runtime: text to phonemes (`SPK_Say`)

```basic
SPK_Say "Enemy fighters incoming."
```

- Strips punctuation into pause tokens (`.`/`!`/`?` → longer pause, `,`/`;`/`:`/` - ` → shorter pause) *before* stripping non-letters, so sentence and clause boundaries still get natural gaps.
- For each word: dictionary lookup; if not found, tries stripping a trailing `S` (and adding the suffix back by the stem's last phoneme: `IH0 Z` after a sibilant S Z SH ZH CH JH, `S` after another voiceless consonant P T K F TH HH, `Z` otherwise) or `IES→Y`; if still not found, spells it letter-by-letter using `spkLetterSeq` (robotic-sounding, but never silently drops a word).
- A word-final possessive `'s` (`Grotuk's`, `boss's`) is looked up as the stem and gets the same suffix (`SPK_AppendSuffix`), inside the word's own record. `s'` (`pilots'`) is just the plural. `tests/spk_suffix_test.bas` covers each suffix class.
- Records word start/end boundaries in the phoneme queue (`spkWordStart`/`spkWordEnd`/`spkWordText$`) so the crawl UI can highlight the word currently being spoken.
- **Do not call `SPK_Say` with a string literal.** All spoken text must live in `gametext.txt` so `bake_speech_dict` can see it and bake the pronunciation. A literal string bypasses that entirely and will either fail to speak (unknown word gets spelled out) or, worse, appear to work locally and then break for anyone who rebuilds the dictionary.

### Runtime: phonemes to waveform (`SPK_Advance`)

Called once per output sample from the audio fill loop (wired in via `snd.bas`), so it has to be cheap: no trig, no allocation.

- Each of the 40 phonemes (39 ARPAbet + silence) has precomputed formant wavetables (`spkWaveLib`, built once by `SPK_BuildAllWaves` at `SPK_Init`, using additive sine harmonics shaped by resonant peaks at each phoneme's F1/F2/F3 frequencies), in two variants (the original 32 harmonics, and the bright HB one) at twelve pitch steps (`spkLvF0`, 92.5 to 174 Hz; steps 3, 6 and 9 are the 110 / 130 / 155 Hz used for unstressed / secondary / primary stress). Building these at runtime per-phoneme would stall the real-time audio path; building them all upfront turns the hot path into a fast array copy.
- Vowels and sonorants read the wavetable directly. Fricatives and stops add or substitute high-pass-filtered noise (cutoff varies by place of articulation, e.g. alveolar `T` is hissier than bilabial `P`); stops have a silent closure phase before a burst.
- Diphthongs (`AY`, `EY`, `OW`, `AW`, `OY`) glide from an onset wavetable to a target vowel's wavetable over the phoneme's duration, rather than using a single fixed formant.
- **Coarticulation**: during a phoneme's 10 ms fade-in, if both it and the previous phoneme are voiced, the waveform crossfades from the previous phoneme's wavetable to the new one. This is what keeps voiced runs from sounding like disconnected clicks.
- **`spkTimeScale`** (1 normally) makes `SPK_Advance` step the synthesizer that many samples per output sample. The crawl sets it to 5 while fast-forwarding, so narration plays 5x faster (it chirps) and stays in sync with the 5x scroll instead of stopping.
- **Speed** comes from `SPK_SetSpeed k` (k = 1.0 is the natural `spkDur` table, about 82 wpm on the crawl text). It compresses unevenly: pauses by k^1.6, vowels by k^1.15, consonants only by k^0.35, because the consonants carry most of the intelligibility in this synth. `SPK_SetPreset 1|2|3` applies the Settings NARRATION presets SLOW / NORMAL / FAST (about 120 / 139 / 161 wpm, checked by `tests/spk_timing_test.bas`).
- **Every `SPK_Say` starts at natural speed** (title, boss callouts, game over). Only the crawl, and the Settings preview, apply the NARRATION preset, by calling `SPK_SetPreset` right after `SPK_Say`.
- The crawl measures each paragraph up front with `SPK_TextSamples&(text, level)`, which saves and restores whatever is playing, and plans one constant scroll speed from that (`src/2d/crawllayout.bas`).

### Clarity features (#236)

Six features, each a flag in `spkFx()` that `SPK_Init` turns on (all but IN, which is off by default) and `--speech-dev` switches live (see [docs/cli.md](../../docs/cli.md)). With all six off the output is the voice from before #236 synthesized from the current tables (`tests/audio_rate_test.bas` pins it as speechNatural and speechFast). None of them changes a phoneme's length: `SPK_PhoneDur&` and `SPK_QueueSamples&` are the same with any setting.

- **GL glides.** The 10 ms edge fade used to dip the level to zero at every phoneme boundary, inside voiced runs too, and the 10 ms table crossfade ran inside that dip. With GL, vowels and sonorants (L M N NG R W Y) join a voiced neighbour (or the release of B/D/G) without the dip and glide over ~28 ms from what it ended on (a diphthong hands over its end target). Next to an obstruent they glide from, or toward, its locus table (P/B to B, T/D to D, K/G to G, F/V to V, TH/DH to DH, S/Z to Z, SH/ZH/CH/JH to ZH), which carries the F2 transition that tells the stops apart. The level glides with the table.
- **BU stop bursts.** P/T/K: closure, a ~6 ms burst through a place resonator (P/B ~900 Hz wide, T/D ~4.2 kHz, K/G ~2.2 kHz compact), then aspiration that fades. B/D/G keep their voice bar and get a ~4 ms burst with voicing straight after it. CH/JH get a louder onset.
- **FR fricatives.** S/Z through a ~5.5 kHz resonator and SH/ZH/CH/JH through a ~2.8 kHz one, instead of a one-pole high-pass that left SH holding all of S's energy; JH gets light voicing. F/V/TH/DH/HH are unchanged.
- **NL nasals and liquids.** M/N/NG are low-passed at ~600 Hz and played quieter (murmur); L/R/W/Y slightly below vowel level; the vowel after them glides `liquid_glide` times the normal length (speech.ini, default 2.5 since #472).
- **HB bright tables.** Harmonics up to ~5 kHz at every pitch (32 harmonics stopped at 3.5 kHz on the 110 Hz unstressed pitch), capped below the device Nyquist, plus a fixed F4 at 3.5 kHz.
- **IN intonation.** Off by default (`feature_intonation=0`): each syllable then takes its stress pitch, 110 Hz unstressed, 130 Hz secondary, 155 Hz primary, with no declination or sentence-final fall. When on, a robot announcer: `SPK_PlanPitch` sets each queued phoneme's pitch when the line is queued. Pitch is per word and flat inside it, so it only changes at a word boundary, as an instant step on a semitone grid. A sentence starts 2 semitones above 110 Hz and declines a little per word; the first word of a clause with a primary stress gets a small accent, the last word falls before `.` `!` (or the end of the text) and lifts before `,` `;` `:` and `?`. Stress is carried by duration (as always) and loudness (unstressed vowels a little quieter). The knobs live in `assets/config/speech.ini` (`speechcfg.bas` loads it at startup; `tests/spk_prosody_test.bas` checks the shipped file holds the `SPK_Init` defaults) and `--speech-dev` nudges them live. The hot path only picks the nearest table and its step.
- **Tuning tool.** `tools/speechtune.bas` (`tools/dev speechtune`, see [docs/cli.md](../../docs/cli.md)) renders a line offline through this module (`src/audio/speechrender.bas`: `SPK_Say`, then `SPK_Advance` into a buffer, with the RNG reseeded so a render repeats), plays it from a scrubbable playhead, and saves the knobs and the `feature_*` switches back to `speech.ini` (`SPK_ProsodySave$` in `speechcfg.bas`). `tests/speechtune_test.bas` covers the render, playhead, loop and ini round trip.

### Consonant sources (#447, #453)

Three consonant sources from the #447 diagnosis, and the formant transitions below, are part of the shipped voice; each is a flag in `spkProto()` that `SPK_Init` turns on, with a `proto_*` key in `speech.ini` (a missing key keeps the `SPK_Init` default) and a **Proto:** row in `tools/speechtune`, so each can still be switched off. The offline critic scores the three together at 58.7% holdout PER against 64.8% without them (`tools/voicecritic/diagnosis-447.md`).

- **HH as a whispered vowel** (`proto_hh_vowel`). HH is white noise through three resonators at the next sound's F1-F3 instead of high-passed noise.
- **B D G release** (`proto_bdg_release`, needs BU). After the release burst, the buzz and its level glide from the stop's locus table straight into the next sound's table and level.
- **P T K aspiration** (`proto_aspiration_vowel`, needs BU). The aspiration after the burst goes through the next sound's F1-F3 resonators instead of a high-pass.
- **N NG brighter** (`proto_nasal_place`, needs NL) stays off: it made N and M harder to recognize.

### Formant transitions (#452, on by default since #460)

`proto_formant_transitions` (needs GL; on in the shipped `speech.ini` and by `SPK_Init`, off with `proto_formant_transitions=0`; a **Proto:** row in `tools/speechtune`) replaces GL's two-table crossfade, whose midpoint is two half-height spectral peaks rather than one moving formant, with a formant track. A vowel or sonorant's track has up to four knots: where its glide in starts (the previous sonorant's formants, or a consonant's onset), where it ends, where its glide out starts, and its end (the next obstruent's onset). A diphthong's formants move between its onset and target in between. The B D G release prototype gets a track from the onset at the release into the next sound. A consonant's onset is its locus table's F1, with F2 and F3 pulled toward the vowel next to it (`SPK_TrPull!`: 0.5 for labials, 0.4 for alveolars, 0.7 for velars, roughly the slopes of locus equations), so G before UW starts low instead of at 2200 Hz. P T K are not pulled: their onset stays at the locus, whose fixed F2 carries their place. After P T K (aspirated) the onset's F1 is the vowel's own, not the locus's low F1 (F1 cutback, #461): a low F1 at voice onset is a voiced-stop cue, and with it K was heard as G. Into a closure F1 still falls to the locus. Glides are half the shipped length (`SPK_TR_GLIDE`), so the formant sweeps are short, except next to P T K, which keep the shipped length; a vowel's glide in after P or T is halved too (#461).

Between two knots the track is cut into keyframes about one formant bandwidth apart (`SPK_TrSteps%`: at most 16, at least 32 samples each), and the buzz crossfades from one keyframe's table to the next, so adjacent peaks overlap and read as one moving peak. A keyframe that is a phoneme's own formants copies its library table; any other is built from its formants with the library's harmonic gains (`SPK_HarmGains`, shared with `SPK_BuildPhoneWaves`). Only the two tables in play exist: the next one is built when playback reaches it (`SPK_TrStep`), so the work is spread over the glide instead of landing on a phoneme's first sample. `tests/spk_transitions_test.bas` covers the switch, the keyframes and the single moving peak.

The per-phoneme work (table copies, resonator and low-pass coefficients, glide plans) is done in `SPK_BuildWave` at the phoneme's first sample, and the coefficients are computed from `SAMPLE_RATE` at `SPK_Init`, so the per-sample path has no trig.

### Voiced fricative and affricate sources (#455; voiced fricatives on by default since #465, affricates since #469)

Two **Proto:** switches for the classes the #447 diagnosis found worst (Z heard as S, DH and V as F, CH and JH as T). Their values are constants next to `SPK_PR_VF` in `speech.bas` (`SPK_VF_*`, `SPK_AF_*`), not `speech_formants.ini` keys, while they are prototypes.

- **Voiced fricatives** (`proto_voiced_fricatives`; on in the shipped `speech.ini` and by `SPK_Init`, off with `proto_voiced_fricatives=0`). DH V Z ZH: the buzz is low-passed (one pole, about 475 Hz) into a voicing bar (`SPK_VF_BUZZ`, in place of the full-band buzz at `level.voiced_fric_buzz`), and the noise is amplitude-modulated at F0 (down to `1 - SPK_VF_AM` at the bottom of each cycle), as a real voiced fricative's is; Z and ZH's hiss is 0.7 times as loud (`SPK_VF_ZNOISE`). The critic scored a quieter bar better down to about 0.1, and lost most of the gain with no bar at all.
- **Affricates** (`proto_affricates`, needs FR; on in the shipped `speech.ini` and by `SPK_Init` since #469). CH JH release at `SPK_AF_REL` of the phoneme instead of `release.affricate`, and the SH-like frication after it rises from `SPK_AF_START` of its peak to the peak over `SPK_AF_RISE` of itself. JH keeps a low-passed voice bar through its closure and gets the voiced fricatives' voicing and pulsed noise after the release.

`tests/spk_fricatives_test.bas` covers both switches. The critic numbers are in the #455 PR; `tools/voicecritic/experiments/455/` holds the configurations. The affricate prototype did not move CH or JH (still heard as T in every variant tried), so it stays off as a record of what was tried.

### Sibilant source (#466, off by default)

`proto_sibilants` (needs FR; on by default since #469, off with `proto_sibilants=0`; a **Proto:** row in `tools/speechtune`) replaces the single noise resonator of S Z SH ZH CH JH. White noise goes through a two-pole Butterworth high-pass, then a resonator; the output is the resonator (peak weight) plus the high-passed noise itself (flat weight). The SH class (SH ZH CH JH) is high-passed at 2.6 kHz, peaks at the F3 of the vowel or sonorant next to it (the next one, else the previous one; kept within 2.2-3 kHz, so rounded vowels lower it) and plays at three times its shipped level. The S class (S Z) is high-passed at 4.5 kHz and peaks at 8 kHz, so it stays above SH. The values are constants next to `SPK_PR_SB` in `speech.bas` (`SPK_SB_*`). In the critic the high-pass was what mattered: the shipped SH at three times its level alone moved SH by 7 points, the high-passed source by 45. With the source on, `proto_affricates` gives JH its first correct recognitions. `tests/spk_sibilants_test.bas` covers the switch; the numbers are in the #466 PR and the configurations in `tools/voicecritic/experiments/466/`.

### Nasal place and velar locus (#475, on by default)

Three **Proto:** switches, on in the shipped `speech.ini` and by `SPK_Init`, for N heard as M and NG as N (most nasals follow a vowel, and the vowel never moved toward the nasal's place) and for G:

- **Nasal glide out** (`proto_nasal_glide_out`; needs NL, GL and formant transitions). A vowel before M N NG glides out, as it does before an obstruent, toward the locus of the stop with the nasal's place (`SPK_NasStop%`: M to B, N to D, NG to G, pulled toward the vowel as `SPK_TrPull!` pulls them), and the nasal's own glide in starts from that same knot, so the vowel's F2 heads to about 900 Hz before M and about 1700 Hz before N.
- **Nasal onset** (`proto_nasal_onset`; needs NL). Over a nasal's glide in the murmur's low-pass fades in from none to full, so the formant movement into the nasal is heard instead of being filtered away.
- **Velar locus** (`proto_velar_locus`). G's onset F2 (and NG's place with the glide out) follows the vowel instead of G's table and pull: `SPK_VelF2!` runs from `SPK_VEL_LO` (1400 Hz) for a vowel F2 of 1000 Hz or less to `SPK_VEL_HI` (2300 Hz) for 2000 Hz or more. G's burst resonator is centred on the same F2 (`SPK_VelBurst`: the vowel after it, else the one before). K is left as it was: with its locus or burst moved the same way, K was recognized worse in every variant tried (the #475 PR has the numbers).

In the critic the three together move holdout PER from 44.9% to 40.6%, N from 54.7% to 22.7% wrong and NG from 81.6% to 28.9%. `tests/spk_nasvel_test.bas` covers the switches; `tools/voicecritic/experiments/475/` has the A/B files.

### Voiced stop closure and tail (#477, on by default)

Two **Proto:** switches for B D G, on in the shipped `speech.ini` and by `SPK_Init`, both needing BU. Before them the closure played the stop's own formant table at `level.voice_bar`, and a B D G before a pause or consonant ended in about 29 ms of plain locus-table buzz at `gain.voiced_stop` (the release prototype only acts before a sonorant), so D was heard as N, M, L and DH:

- **Voice bar** (`proto_voice_bar`). The closure voicing goes through the voiced fricatives' one-pole low-pass (`SPK_VF_LP`, about 475 Hz) at `SPK_VB_LEVEL` (0.05): a low hum with no formants.
- **Voiced stop tail** (`proto_voiced_stop_tail`). A B D G not followed by a vowel or sonorant releases at `SPK_VST_REL` (0.75) of itself instead of `release.voiced_stop`, and the voicing after the burst starts at `SPK_VST_TAIL` (0.25) times `gain.voiced_stop` and fades to nothing by the end.

In the critic the two together move train PER from 43.1% to 40.6% and holdout from 40.6% to 40.2%; D from 65.8% to 49.7% wrong, B from 47.9% to 35.2%, G from 87.2% to 78.7%, and the voiced stops before a pause from 68.2% to 50.6%. `tests/spk_vstop_test.bas` covers the switches; `tools/voicecritic/experiments/477/` has the A/B files.

### Vowel durations and diphthong onset (#479, on by default)

Two **Proto:** switches, on in the shipped `speech.ini` and by `SPK_Init`, for tense and long vowels heard as their lax counterparts and AY heard as EY:

- **Vowel durations** (`proto_vowel_durations`). Before it every vowel of a stress level lasted the same (`dur.vowel.*`). With it a stressed vowel lasts `spkVdK` times that: (its intrinsic duration / `SPK_VD_REF`, 260 ms) ^ `SPK_VD_POW` (1). The intrinsic durations in `SPK_Init` (IY 240, IH 180, EY 270, EH 200, AE 330, AA 260, AO 310, OW 260, UH 200, UW 260, AH 230, ER 260, AY 350, AW 380, OY 370 ms) are a starting point after Peterson & Lehiste (1960), not checked against the paper, kept because the critic scored them better than the gentler and stronger variants tried. Unstressed vowels and consonants keep their length; the corpus renders 0.02% shorter.
- **Diphthong onset** (`proto_diphthong_onset`). AY AW OY hold their onset formants for `SPK_DIH_HOLD` (0.35) of the vowel, then glide to the target over the rest; before, the glide started at the first sample. With formant transitions this is a knot at the end of the hold; without them the table crossfade waits as long. EY and OW are unchanged.

AY's onset F2 in `speech_formants.ini` is 1200 Hz (was 1640, close to EH's 1840). In the critic the switches and the new F2 together move train PER from 40.6% to 39.0% and holdout from 40.2% to 37.7%; AY from 91.4% to 24.1% wrong (EY 18 times before), AW from 88.9% to 61.1%, IH 27.2% to 20.6%, AE 64.7% to 58.8%, AO 50.8% to 43.1%. IY did not move (61.5% to 60.7%, still heard as IH), and the nasal and voiced stop classes are about 3 points worse with vowel durations on. `tests/spk_vowel_test.bas` covers the switches; `tools/voicecritic/experiments/479/` has the A/B files.

### K burst (#487, on by default)

Two **Proto:** switches, on in the shipped `speech.ini` and by `SPK_Init`, both needing BU, for K heard as T (59.5% wrong, T 33 times; 27 of those were a K before a pause, 13 the final K of Grotuk):

- **K compact burst** (`proto_k_compact_burst`). K's burst goes through a resonator `SPK_KC_BW` (300 Hz) wide at `K.noise_fc` instead of `K.noise_bw` (700), at `SPK_KC_LV` (1.5) times `level.burst`: one dominant mid-frequency peak, as a velar burst has, against T's diffuse high burst.
- **K multiple burst** (`proto_k_multiple_burst`). After the burst, `SPK_KM_N` - 1 (2) further transients through the same resonator, `SPK_KM_GAP` (480 samples at 48 kHz, 10 ms) apart and `SPK_KM_LEN` (96, 2 ms) long, each `SPK_KM_LV` (0.6) times as loud as the one before, added to the aspiration.

In the critic the two together move train PER from 39.0% to 37.8% and holdout from 37.7% to 37.4%; K from 59.5% to 47.3% wrong (heard as T 21 times instead of 33), K before a pause from 78.6% to 50.0%. A longer K aspiration (an earlier release, its noise weighted to the vowel's F2 and F3, or through the vowel before a final K) and a burst peak that follows a back vowel (with the locus unchanged) did not help K on the train set and were left out; the #487 PR has every attempt. `tests/spk_kburst_test.bas` covers the switches; `tools/voicecritic/experiments/487/` has the A/B files.

### T aspiration (#504, on by default)

One **Proto:** switch, on in the shipped `speech.ini` and by `SPK_Init`, needing BU and `proto_aspiration_vowel`:

- **T aspiration** (`proto_t_aspiration`). Before a vowel or sonorant, T's aspiration weights the next sound's F1, F2 and F3 resonators `SPK_TA_W1`..`SPK_TA_W3` (0.1, 0.4, 0.8) instead of 0.5, 0.7, 0.5, and adds T's burst resonator (`T.noise_fc` 4200 Hz, `T.noise_bw` 2000) at `SPK_TA_PL` (0.8): a high alveolar hiss instead of the same vowel-shaped noise P and K get. The burst, the timing, P, K and a T before a pause or consonant are unchanged.

In the critic it moves train PER from 37.8% to 37.0% and holdout from 37.4% to 37.0%; T from 22.5% to 15.8% wrong (heard as P 13 times before, at most 2 now), with K (47.3% to 44.6%) and P (25.0% to 21.7%) a little better too. Also tried, and left out because they made the train set worse or did not change it: a per-stop release point (K's aspiration longer, P's shorter, which turned P into B), the same reshaping for K (narrow, at the vowel's F2) and P (low, diffuse, quieter), the aspiration of a stop before a pause through its own burst resonator (K heard as T fell, but K got worse on train), and a weaker release before another stop. The #504 PR has every attempt. `tests/spk_tasp_test.bas` covers the switch; `tools/voicecritic/experiments/504/` has the A/B files.

### G burst and voice onset (#519, on by default)

Two **Proto:** switches, on in the shipped `speech.ini` and by `SPK_Init`, both needing BU:

- **G compact burst** (`proto_g_compact_burst`). G's release burst goes through a resonator `SPK_GC_BW` = 300 Hz wide (instead of `G.noise_bw`, 700) at the same centre (the velar locus F2 with `proto_velar_locus` and a vowel or sonorant next to it, else `G.noise_fc`), `SPK_GC_LV` = 2 times `level.voiced_burst`: a compact velar peak, as K's (#487).
- **G voice onset** (`proto_g_voice_onset`). The voicing after G's release (the buzz and the release glide into the next sound) fades in linearly over `SPK_GV_LEN` = 960 samples at 48 kHz (20 ms), so the burst is heard on its own first: a short-lag voice onset instead of full voicing straight after the burst. The closure, the burst and every duration are unchanged.

In the critic the two together move train PER from 37.0% to 35.8% and holdout from 37.0% to 36.6%; G from 76.6% to 53.2% wrong, G before R or L (mostly the G of Grotuk) from 21 of 23 wrong to 14, with K, D and B within 2 errors. Also tried, and left out because they did not help G or the train set: a louder or longer burst alone, two further release transients (as K's, which made K worse), a louder closure voice bar, a velar pinch (the onset F3 just above F2), a burst before R or L placed by the vowel after the liquid or at a fixed centre, an earlier or later release before R or L, and noise through the next sound's formants after the burst. The #519 PR has every attempt. `tests/spk_gburst_test.bas` covers the switches; `tools/voicecritic/experiments/519/` has the A/B files.

### Voices (#623)

`speech.ini` names voices, one key each: `voice.<id>=<semitones>` (-8 to 8, clamped with a warning; at most 16). `SPK_SetVoice "<id>"`, right after `SPK_Say`, speaks the line just queued in that voice:

```basic
SPK_Say GTEXT_Get$(key$) : SPK_SetVoice "stan"
```

- **The default voice** is every line that names none. Its shift is 0, the voice code is skipped for it, and its samples are the shipped ones bit for bit. It cannot be given a shift.
- **A voice ends with its line.** Every new line (and `SPK_Say ""`) starts in the default voice, as it starts at natural speed, so nothing has to be put back. `SPK_SetVoice ""` goes back sooner. A pause keeps the line's voice, `SPK_TextSamples&` leaves it alone, and the Settings sample is a new line, so it is in the default voice.
- **In the cantinas** `assets/config/venues.ini` says who has which voice ([narrator.md](../../docs/narrator.md#the-voices), #637).
- **An unknown name** is the default voice, with a `SPEECH WARNING` on the debug console.
- **Only pitch changes.** Phoneme lengths, `SPK_QueueSamples&` and `SPK_CurPhone%` do not depend on the voice, and neither do the noise stream and the hiss of fricatives and bursts.

The shift multiplies every pitch of the line, so its contour keeps its shape. While the shifted stress pitches (110 to 155 Hz) stay inside the wavetables' 92.5 to 174 Hz, about -3 to +2 semitones, the nearest table is used and the formants stay put. Beyond that the tables are read faster or slower than they were built for, which moves the formants too, as a smaller or larger speaker's would be: `SPK_VoiceTract!` gives the factor, the part of the shift that does not fit (x1.19 for +5 semitones, x0.94 for -4). It is one factor for the whole line, so the vocal tract does not change size from syllable to syllable, and the noise shaped by a vowel's formants (HH, P T K aspiration) moves with it.

Phoneme error rate in the critic (train / holdout; a lower rate is clearer, and the tables were tuned at the default pitch):

| shift | -7 | -6 | -4 (oilspell) | -3 (stan) | -2 | 0 (default) | +3 (sansan) | +5 | +8 |
|---|---|---|---|---|---|---|---|---|---|
| train | 50.6% | 45.9% | 41.7% | 39.0% | 36.4% | 35.8% | 36.6% | 37.3% | 42.3% |
| holdout | 49.9% | 45.1% | 40.7% | 38.9% | 36.2% | 36.6% | 39.3% | 38.3% | 41.9% |

Taking the nearest table for each syllable instead of one factor for the line was compared with the HH and aspiration noise still unshifted: 43.0% / 45.9% against 38.7% / 39.7% at +5, but 39.8% / 39.3% against 41.5% / 40.9% at -4. Moving that noise with the formants then gave the +5 figures in the table.

To compare a voice with the default: `tools/dev speechtune --voice <id>` (**A** flips, **-** and **=** move the shift), `--speech-dev` in the game (**V** steps the test line through the voices), `tools/dev voicerender --voice <id>`. `tests/spk_voice_test.bas` covers all of this.

## Public API

```basic
SPK_Init                          ' once at startup: builds wavetables, loads the dictionary
SPK_Say text$                     ' queue text for speech (text$ must come from gametext.txt; an & is read as AND)
SPK_SayPhones ph$                ' queue raw ARPAbet ("B IH1 T | B EH1 T ."), no dictionary; for tuning and tests
SPK_FormantsLoadFile%(path$)      ' lay a formants ini over the shipped tables, rebuilding only what changed
SPK_SetPreset level               ' narration speed preset: 1 SLOW, 2 NORMAL, 3 FAST
SPK_SetVoice id$                  ' right after SPK_Say: this line in voice.<id> of speech.ini ("" = the default voice)
SPK_SetSpeed k                    ' raw speed factor (1.0 = natural table)
SPK_QueueSamples&()               ' samples the queued utterance will take at the current speed
SPK_TextSamples&(text$, level)   ' samples text$ would take at a preset, without disturbing current speech
SPK_PhoneDur&(phone, stress)      ' scaled duration of one phoneme
SPK_Advance                       ' once per audio sample; result lands in spkSampleOut
SPK_Tick                          ' once per game frame (main loop): moves the game-time position
SPK_IsPlaying%()                  ' -1 while an utterance is still playing (game time), 0 when done
SPK_CurWord$()                    ' word currently being spoken (game time), "" between words (for UI highlight)
SPK_CurWordOcc%()                 ' 0-based occurrence index, for highlighting repeated words correctly
```

### Game time vs. audio time (#329)

The synthesizer (`spkPhoneIdx` / `spkSamplePos`) runs as fast as the audio device drains the buffer, which depends on the machine, the audio device, and whether the run is capped at 60 fps. Nothing the game decides reads it. `SPK_Tick` moves a second position (`spkClkIdx` / `spkClkPos`) by `AUD_FrameSamples&` (735 at the reference rate) output samples (times `spkTimeScale`) every frame, and `SPK_IsPlaying%`, `SPK_CurWord$` and `SPK_CurWordOcc%` report that one, so when the crawl starts each paragraph and which word it highlights depend on the frame count alone. At 60 fps the two positions move together. When frames run slower than real time the voice finishes first and the highlight catches up; when they run faster (an uncapped scripted run) the next `SPK_Say` cuts off audio nobody hears. `tests/narr_drain_test.bas` checks this with the audio drain starved, normal, flooded and jittery.

**Audio lock (#393).** The frame clock alone drifts from the voice whenever frames run slower than 60 fps: the voice runs ahead and the gap grows with every second of the crawl. In interactive play (`spkAudioLock`, set by the main loop when no input script is running) `SPK_Tick` also moves the clock up to what the listener hears: the synth position at the output sample that is `spkBuffered` (`_SNDRAWLEN` of the device) behind the newest one, read from a per-sample ring (`SPK_HeardSynth&`). The clock never falls behind that and still advances `AUD_FrameSamples&` per frame, so a dead audio device cannot stall the crawl. Scripted runs leave the lock off and stay frame-deterministic. `tests/narr_sync_test.bas` models the device and checks the offset across the whole intro crawl.

**Device rate (#400).** The voice is synthesized at the device's rate, with phoneme lengths, the edge fade, the voice pitch (`spkWaveStep`) and the noise high-pass coefficients (`AUD_Decay#`) reinterpreted against 48000 Hz, the rate the voice was tuned at (see "Audio sample rate" in `CONTEXT.md`). `spkBuffered` is `_SNDRAWLEN * SAMPLE_RATE`, now the true number of queued output samples. The frame clock and `SPK_TextSamples&` pacing stay in 735-sample frames (`audTune / 60`), as at 44100 Hz, so crawl and boss-shield timing do not change with the device.

## Known limitations and gotchas

- **Coverage is closed-world by design.** Anything not baked into `speech_dict.txt` gets spelled out letter-by-letter. Jarring, but deliberate as a fail-safe rather than silence. The real fix for a bad-sounding word is always adding it to `assets/custom_words.txt` and re-baking, not special-casing it in code.
- **`bake_speech_dict`'s text-processing pre-pass must stay in sync with `SPK_Say`'s.** If one strips a character the other doesn't, words that look identical at bake time and runtime can end up mismatched.
- **Single active utterance.** `SPK_Say` resets the phoneme queue. Calling it again before `SPK_IsPlaying%()` returns 0 cuts off whatever was still being said.
- **Formant, duration and level tables are data** (#440): `assets/config/speech_formants.ini` (Peterson & Barney 1952 for vowels, Klatt 1980 approximations for consonants), embedded as `SPKFORMANTS` in every program that includes `speech.bas` and read by `SPK_Init`, which refuses a file missing a key (`spkFmErr`). Values are kept as Double, the type of the literals they replaced, so the file as first extracted reproduced the voice from before bit for bit; the shipped values are now those of tuning run r1 (#449). For tuning, `SPK_FormantsLoad%(text)` / `SPK_FormantsLoadFile%(path)` lay an override over the shipped values (a key left out keeps its shipped value) and rebuild only the wavetables of phonemes whose formants changed (`SPK_BuildPhoneWaves`; all of them for a `table.*` or `L.notch*` change). A few legacy-only constants (the features-off closure fractions and noise levels) stay in the code.

## Testing in isolation

`tests/audio_rate_test.bas` hashes two rendered lines with every clarity feature on and off (consonant sources off) and one in the shipped voice (`speechShipped`), so any change to the synthesis path that alters a sample fails it. `tests/spk_formants_test.bas` covers the tables-as-data loader and the per-phoneme rebuild, `tests/spk_sayphones_test.bas` `SPK_SayPhones`. For judging intelligibility there is the offline voice critic (`tools/voicecritic`, `tools/dev critic`), which renders lines with `tools/voicerender.bas` and scores them with a phoneme recognizer. The build-time check is `bake_speech_dict`, which fails on a missing pronunciation and so catches the most common real bug (new dialogue text with a word that can't be pronounced) before it ships. Run it after any `gametext.txt`/`gamevalues.ini` change:

```bash
bash tools/bake_speech_dict
```

Finally, verify audibly: build and run the game, trigger a crawl or callout, and listen. If you're changing formant/duration tables or coarticulation logic, there's no substitute for listening to the result.
