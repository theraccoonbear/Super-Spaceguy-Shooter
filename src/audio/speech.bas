' ============================================================
' speech.bas -- robotic phoneme speech synthesizer
' Lookup table baked from CMU Pronouncing Dictionary.
' Call SPK_Init once, then SPK_Say(text) to queue speech.
' SPK_Fill returns one sample per call; wire into audio fill loop.
' ============================================================

CONST SPK_DICT_MAX  = 2048   ' max dictionary word entries — sized well above any plausible game text
CONST SPK_PHONE_MAX = 2048   ' max queued phonemes per utterance
DIM SHARED SPK_FADE AS LONG  ' 441 samples at AUTHOR_RATE: fade at phoneme edges; set by SPK_Init

' ---- ARPAbet phoneme IDs (order must match SPK_NAMES$ below) ----
CONST SPK_AA=0:CONST SPK_AE=1:CONST SPK_AH=2:CONST SPK_AO=3:CONST SPK_AW=4
CONST SPK_AY=5:CONST SPK_EH=6:CONST SPK_ER=7:CONST SPK_EY=8:CONST SPK_IH=9
CONST SPK_IY=10:CONST SPK_OW=11:CONST SPK_OY=12:CONST SPK_UH=13:CONST SPK_UW=14
CONST SPK_L=15:CONST SPK_M=16:CONST SPK_N=17:CONST SPK_NG=18:CONST SPK_R=19
CONST SPK_W=20:CONST SPK_YW=21:CONST SPK_DH=22:CONST SPK_V=23:CONST SPK_Z=24
CONST SPK_ZH=25:CONST SPK_B=26:CONST SPK_D=27:CONST SPK_G=28:CONST SPK_F=29
CONST SPK_S=30:CONST SPK_SH=31:CONST SPK_TH=32:CONST SPK_HH=33:CONST SPK_P=34
CONST SPK_T=35:CONST SPK_K=36:CONST SPK_CH=37:CONST SPK_JH=38:CONST SPK_SIL=39

' Phoneme name tokens in ID order (used for lookup at load time)
CONST SPK_NAMES = "AA AE AH AO AW AY EH ER EY IH IY OW OY UH UW L M N NG R W Y DH V Z ZH B D G F S SH TH HH P T K CH JH SIL"

' Duration in samples per phoneme per stress level (0=unstressed 1=primary 2=secondary)
DIM SHARED spkDur(0 TO 39, 0 TO 2) AS LONG  '  samples at AUTHOR_RATE; SPK_PhoneDur scales them to the device rate

' Dictionary
DIM SHARED spkDictCount AS INTEGER
DIM SHARED spkDictWord(0 TO SPK_DICT_MAX - 1) AS STRING
DIM SHARED spkDictPhoneLen(0 TO SPK_DICT_MAX - 1) AS INTEGER
DIM SHARED spkDictPh(0 TO SPK_DICT_MAX - 1, 0 TO 15) AS INTEGER
DIM SHARED spkDictSt(0 TO SPK_DICT_MAX - 1, 0 TO 15) AS INTEGER

' Letter-name fallback sequences (A-Z spelled as robot letter-names)
' Format: space-separated "PHONEMEstress" tokens
DIM SHARED spkLetterSeq(0 TO 25) AS STRING

' Utterance playhead
DIM SHARED spkPhones(0 TO SPK_PHONE_MAX - 1) AS INTEGER
DIM SHARED spkStress(0 TO SPK_PHONE_MAX - 1) AS INTEGER
DIM SHARED spkPhoneCount AS INTEGER
DIM SHARED spkPhoneIdx   AS INTEGER
DIM SHARED spkSamplePos  AS LONG
DIM SHARED spkSampleOut  AS SINGLE  ' current sample; written by SPK_Advance, read by snd.bas
' The utterance's position in game time (SPK_Tick, once per frame), which SPK_IsPlaying%
' and SPK_CurWord$ report. The synth position above moves as fast as the audio device
' drains, so state read from it would depend on frame rate (#329).
DIM SHARED spkClkIdx AS INTEGER
DIM SHARED spkClkPos AS LONG

' Audio lock (#393): the frame clock above runs 735 samples per frame, so it falls behind the voice
' whenever frames run slower than the device drains.
' With spkAudioLock on, SPK_Tick also moves the clock up to the sample the listener is hearing:
' the synth position (spkSynthTotal) at the output sample that is spkBuffered samples behind the
' newest one (spkSynthAt ring). The clock never falls behind that, and never runs backwards.
CONST SPK_RING = 32768  ' a power of two above AUDIO_BUFFER_TARGET seconds at the highest device rate (192000 Hz)
DIM SHARED spkAudioLock AS INTEGER
DIM SHARED spkBuffered AS LONG       ' output samples queued in the audio device; set by the main loop before SPK_Tick
DIM SHARED spkSynthTotal AS LONG     ' synth samples produced while an utterance was queued
DIM SHARED spkOutTotal AS LONG
DIM SHARED spkSayBase AS LONG        ' spkSynthTotal when the current utterance was queued
DIM SHARED spkClkTotal AS LONG       ' synth samples the clock has moved through this utterance
DIM SHARED spkSynthAt(0 TO SPK_RING - 1) AS LONG

' Formant synthesis
' F1/F2 per phoneme (Hz, Peterson & Barney 1952 for vowels; Klatt 1980 for consonants)
DIM SHARED spkF1(0 TO 39) AS SINGLE
DIM SHARED spkF2(0 TO 39) AS SINGLE
' Voiced-source wavetable (512 samples per phoneme+stress; library pre-built at init)
' Building at runtime from trig would stall the audio fill loop and kill _SNDRAW.
CONST SPK_WAVE_LEN = 512
' Pitch steps (#236): a quantized ladder of voice pitches, about a semitone apart. Steps 3, 6 and 9
' are the 110 / 130 / 155 Hz the voice always used for unstressed / secondary / primary stress.
CONST SPK_NLV = 12
' [variant][phone][pitch step][sample]; variant 0 is the original 32-harmonic table, 1 the bright one (HB)
DIM SHARED spkWaveLib(0 TO 1, 0 TO 39, 0 TO SPK_NLV - 1, 0 TO SPK_WAVE_LEN - 1) AS SINGLE
DIM SHARED spkLvF0(0 TO SPK_NLV - 1) AS SINGLE
DIM SHARED spkWave(0 TO SPK_WAVE_LEN - 1) AS SINGLE      ' active phoneme wavetable
DIM SHARED spkWavePrev(0 TO SPK_WAVE_LEN - 1) AS SINGLE  ' previous phoneme (coarticulation blend)
DIM SHARED spkWaveB(0 TO SPK_WAVE_LEN - 1) AS SINGLE     ' diphthong glide target
DIM SHARED spkWaveNext(0 TO SPK_WAVE_LEN - 1) AS SINGLE  ' GL: locus of the next obstruent, glided toward at the end

' Clarity features (#236), each switchable live by --speech-dev; SPK_Init turns them all on.
' With all of them off the output is the voice from before #236 (with the tables in speech_formants.ini).
CONST SPK_FX_N = 6
CONST SPK_FX_GL = 0   ' glides: no level notch between voiced sounds, formant glides into and out of consonants
CONST SPK_FX_BU = 1   ' stop bursts shaped by place, aspiration, B/D/G release bursts
CONST SPK_FX_FR = 2   ' S/Z and SH/ZH/CH/JH through resonators instead of a one-pole high-pass
CONST SPK_FX_NL = 3   ' nasal murmur (low-passed, quieter M/N/NG), liquids slightly below vowels and glided
CONST SPK_FX_HB = 4   ' bright tables: harmonics to ~5 kHz plus a fixed F4
CONST SPK_FX_IN = 5   ' phrase intonation on the pitch-step ladder
DIM SHARED spkFx(0 TO SPK_FX_N - 1) AS INTEGER
' Consonant sources (#447, #453, #475): SPK_Init turns all on but N NG brighter (spkPrDef);
' speech.ini (proto_* keys) and tools/speechtune switch each one. All four off is the voice from before #447.
CONST SPK_PR_N = 20
CONST SPK_PR_HH = 0    ' HH: noise through resonators at the next sound's F1-F3 (a whispered vowel)
CONST SPK_PR_BDG = 1   ' B D G (with BU): after the release, glide from the locus straight into the next sound at its level
CONST SPK_PR_ASP = 2   ' P T K (with BU): aspiration through resonators at the next sound's F1-F3
CONST SPK_PR_NAS = 3   ' N NG (with NL): the murmur's low-pass at about four times the cutoff, so F2 survives
CONST SPK_PR_TR = 4    ' (with GL, #452) F1-F3 move across a glide: a run of interpolated tables instead of a two-table crossfade
CONST SPK_PR_VF = 5    ' (#455) DH V Z ZH: a low-passed voicing buzz under noise amplitude-modulated at F0
CONST SPK_PR_AF = 6    ' (with FR, #455) CH JH: an earlier release, then a longer rising SH-like frication
CONST SPK_PR_SB = 7    ' (with FR, #466) S Z SH ZH CH JH: high-passed noise with a broad peak (SH class low, following the vowel's F3)
CONST SPK_PR_NGO = 8   ' (with NL, TR, #475) a vowel glides out toward a following M N NG's place: the B D G locus
CONST SPK_PR_NLP = 9   ' (with NL, #475) M N NG: the murmur's low-pass fades in over the glide in, so its F2 movement is heard
CONST SPK_PR_VEL = 10  ' (with TR, #475) G (and NG with NGO): locus F2 and burst centre follow the vowel, low before back vowels; K stays (moved, K was recognized worse)
CONST SPK_PR_VB = 11   ' (with BU, #477) B D G: the closure voicing low-passed to a hum instead of the stop's formant table
CONST SPK_PR_VST = 12  ' (with BU, #477) B D G not before a sonorant: a later release, the voicing after it fading out
CONST SPK_PR_VD = 13   ' (#479) stressed vowels last their intrinsic length: long vowels and diphthongs longer, lax ones shorter (spkVdK)
CONST SPK_PR_DIH = 14  ' (#479) AY AW OY hold their onset for SPK_DIH_HOLD of the vowel before gliding to the target
CONST SPK_PR_KC = 15   ' (with BU, #487) K: a compact burst, narrower and louder than the shipped K and T bursts
CONST SPK_PR_KM = 16   ' (with BU, #487) K: further release transients after the burst (a double or triple burst)
CONST SPK_PR_TASP = 17 ' (with BU, ASP, #504) T: aspiration weighted toward the next sound's F3, plus T's burst resonator (a high, alveolar hiss)
CONST SPK_PR_GC = 18   ' (with BU, #519) G: a compact burst, narrower and louder than the shipped G burst (as K's, #487)
CONST SPK_PR_GV = 19   ' (with BU, #519) G: the voicing after the release fades in over SPK_GV_LEN (a short-lag VOT), the burst alone first
' #477 voiced stop values (compile-time; tuned with the critic)
CONST SPK_VB_LEVEL = 0.05  ' level of the low-passed closure voicing (low-passed like the voiced fricatives' buzz, SPK_VF_LP)
CONST SPK_VST_REL = 0.75   ' release at this fraction when not before a sonorant (release.voiced_stop otherwise)
CONST SPK_VST_TAIL = 0.25  ' the voicing after that release starts at this times gain.voiced_stop and fades to 0
' #479 vowel durations and diphthong onset (compile-time; tuned with the critic)
CONST SPK_VD_REF = 260     ' a stressed vowel's factor is (its intrinsic ms / this) ^ SPK_VD_POW (SPK_Init sets the ms)
CONST SPK_VD_POW = 1
CONST SPK_DIH_HOLD = 0.35  ' AY AW OY: the steady onset, as a fraction of the vowel
' #487 K burst (compile-time; tuned with the critic)
CONST SPK_KC_BW = 300      ' compact burst: K's burst resonator bandwidth (Hz; K.noise_bw otherwise)
CONST SPK_KC_LV = 1.5      ' and its level, times level.burst
CONST SPK_KM_N = 3         ' multiple burst: transients in all, the first being the burst itself
CONST SPK_KM_GAP = 480     ' samples at 48 kHz from one transient's start to the next
CONST SPK_KM_LEN = 96      ' samples at 48 kHz each later transient lasts
CONST SPK_KM_LV = 0.6      ' each later transient this times the level of the one before
' #504 T aspiration (compile-time; tuned with the critic): F1, F2, F3 weights (shipped 0.5, 0.7, 0.5), and T's burst
' resonator (T.noise_fc, T.noise_bw) added at SPK_TA_PL
CONST SPK_TA_W1 = 0.1
CONST SPK_TA_W2 = 0.4
CONST SPK_TA_W3 = 0.8
CONST SPK_TA_PL = 0.8
' #519: G's compact burst (proto_g_compact_burst) and its voicing onset (proto_g_voice_onset)
CONST SPK_GC_BW = 300      ' G's burst resonator bandwidth (Hz; G.noise_bw otherwise), centred as before
CONST SPK_GC_LV = 2        ' and its level, times level.voiced_burst
CONST SPK_GV_LEN = 960     ' samples at 48 kHz (20 ms) over which the voicing after G's release fades in
' #475 velar locus: F2 from SPK_VEL_LO (vowel F2 at or below SPK_VEL_VLO) to SPK_VEL_HI (at or above SPK_VEL_VHI)
CONST SPK_VEL_LO = 1400
CONST SPK_VEL_HI = 2300
CONST SPK_VEL_VLO = 1000
CONST SPK_VEL_VHI = 2000
' #455 prototype values (compile-time, like SPK_TR_GLIDE; tuned with the critic)
CONST SPK_VF_BUZZ = 0.16   ' voiced fricatives: level of the low-passed buzz (the shipped buzz is level.voiced_fric_buzz)
CONST SPK_VF_LP = 0.06     ' its one-pole low-pass at 48 kHz (about 475 Hz)
CONST SPK_VF_AM = 0.8      ' the noise is (1 - this) at the bottom of each F0 cycle, 1 at the top
CONST SPK_VF_NOISE = 1     ' DH V: times the shipped noise level
CONST SPK_VF_ZNOISE = 0.7  ' Z ZH: times the shipped noise level
CONST SPK_AF_REL = 0.15    ' affricates: the release at this fraction (release.affricate in the shipped voice)
CONST SPK_AF_ONSET = 1.8   ' the burst samples this many times louder (level.affricate_onset)
CONST SPK_AF_NOISE = 0.3   ' frication level at its peak (level.affricate_noise)
CONST SPK_AF_START = 0.3   ' the frication starts at this fraction of its peak
CONST SPK_AF_RISE = 0.6    ' and reaches it over this fraction of itself
' #466 sibilant source: noise through a two-pole high-pass, then (peak weight) a resonator plus
' (flat weight) the high-passed noise itself. S Z are the S class, SH ZH CH JH the SH class.
CONST SPK_SB_SHP = 2600    ' SH class: high-pass cutoff (Hz)
CONST SPK_SB_SHFC = 2600   ' peak centre when no vowel or sonorant is next to it
CONST SPK_SB_SHLO = 2200   ' otherwise the neighbour's F3, kept inside SHLO..SHHI (lip rounding lowers it)
CONST SPK_SB_SHHI = 3000
CONST SPK_SB_SHBW = 1000   ' peak bandwidth (Hz)
CONST SPK_SB_SHPK = 1      ' peak and flat weights
CONST SPK_SB_SHFL = 0.2
CONST SPK_SB_SHLV = 3      ' times the shipped noise level (the critic scored 0.22 far too quiet for SH)
CONST SPK_SB_SP = 4500     ' S class: high-pass cutoff, peak centre and bandwidth (Hz), weights, level
CONST SPK_SB_SFC = 8000
CONST SPK_SB_SBW = 3000
CONST SPK_SB_SPK = 0.8
CONST SPK_SB_SFL = 0.5
CONST SPK_SB_SLV = 1
DIM SHARED spkProto(0 TO SPK_PR_N - 1) AS INTEGER, spkPrDef(0 TO SPK_PR_N - 1) AS INTEGER
' Formant transitions (#452). A glide's formant track is a few knots (start, end of the glide in, start of
' the glide out, end); between two knots it is cut into keyframes about one formant bandwidth apart, and
' the buzz crossfades from one keyframe's table to the next. Only the two tables in play exist at a time:
' the next one is built when playback reaches it (SPK_TrStep), so the cost is spread over the glide.
CONST SPK_TR_MAX = 64        ' keyframes per phoneme
CONST SPK_TR_STEPS = 16      ' at most this many keyframe steps between two knots
CONST SPK_TR_MINSEG = 32     ' and at least this many samples per step
CONST SPK_TR_GLIDE = 0.5    ' glides (liquid ones too) at this fraction of the shipped length, so the sweeps are short; not next to P T K (but into a vowel after P T, #461)
DIM SHARED spkTrOn AS INTEGER, spkTrN AS INTEGER, spkTrSeg AS INTEGER, spkTrCur AS INTEGER
DIM SHARED spkTrVar AS INTEGER, spkTrLv AS INTEGER
DIM SHARED spkTrPos(0 TO SPK_TR_MAX - 1) AS LONG
DIM SHARED spkTrF(0 TO SPK_TR_MAX - 1, 0 TO 3) AS SINGLE  ' F1, F2, F3 and the weight of L's notch
DIM SHARED spkTrLib(0 TO SPK_TR_MAX - 1) AS INTEGER       ' a phoneme whose library table this keyframe is, or -1
DIM SHARED spkTrKp(0 TO 4) AS LONG, spkTrKf(0 TO 4, 0 TO 3) AS SINGLE, spkTrKl(0 TO 4) AS INTEGER  ' the knots
DIM SHARED spkTrTab(0 TO 1, 0 TO SPK_WAVE_LEN - 1) AS SINGLE           ' keyframe spkTrSeg (slot spkTrCur) and the one after
DIM SHARED spkTrSin(0 TO SPK_WAVE_LEN - 1) AS SINGLE
DIM SHARED spkPrOn AS INTEGER, spkPrRel AS INTEGER     ' this phoneme uses the HH / P T K resonators, the B D G release glide
DIM SHARED spkVstOn AS INTEGER   ' #477: this B D G is not before a sonorant (proto_voiced_stop_tail)
DIM SHARED spkPrA1(0 TO 2) AS SINGLE, spkPrA2(0 TO 2) AS SINGLE, spkPrG(0 TO 2) AS SINGLE
DIM SHARED spkPrY1(0 TO 2) AS SINGLE, spkPrY2(0 TO 2) AS SINGLE, spkPrW(0 TO 2) AS SINGLE
DIM SHARED spkGainNx AS SINGLE, spkNasK AS SINGLE
DIM SHARED spkPF0(0 TO SPK_PHONE_MAX - 1) AS SINGLE   ' IN: voice pitch in Hz per queued phoneme (SPK_PlanPitch)
DIM SHARED spkBrk(0 TO SPK_PHONE_MAX - 1) AS INTEGER  ' break after a clause at this phoneme: 1 comma, 2 period, 3 question
CONST SPK_IN_REF = 110     ' IN: pitches are semitones from this (the old unstressed pitch)
CONST SPK_IN_START = 2     ' a sentence starts this many semitones up
CONST SPK_IN_FLOOR = -2    ' declination stops here
CONST SPK_IN_LO = -3       ' the pitch range the tables cover (92.5 to 174 Hz)
CONST SPK_IN_HI = 8
' IN prosody knobs (#236): defaults here, assets/config/speech.ini overrides them (speechcfg.bas),
' --speech-dev nudges them live
CONST SPK_PK_N = 10
CONST SPK_PK_STEP = 0      ' pitch quantum, semitones
CONST SPK_PK_DECL = 1      ' declination per word, semitones
CONST SPK_PK_ACC = 2       ' accent size, semitones
CONST SPK_PK_NACC = 3      ' accents per phrase (the first words with a primary stress)
CONST SPK_PK_FALL = 4      ' final fall at . ! or the end, semitones
CONST SPK_PK_RISE = 5      ' lift at , ; : (a question lifts 1.5 times as much), semitones
CONST SPK_PK_SPREAD = 6    ' stress pitch spread inside a word: 0 flat .. 1 the old 110/130/155 Hz
CONST SPK_PK_GPITCH = 7    ' GL also slides pitch over a glide (0 off: pitch only ever steps)
CONST SPK_PK_LIQ = 8       ' NL: glide length into a vowel after L R W Y, times the normal glide
CONST SPK_PK_LOUD = 9      ' unstressed vowels this many dB quieter (IN)
DIM SHARED spkPk(0 TO SPK_PK_N - 1) AS SINGLE
DIM SHARED spkPkDef(0 TO SPK_PK_N - 1) AS SINGLE, spkPkMin(0 TO SPK_PK_N - 1) AS SINGLE
DIM SHARED spkPkMax(0 TO SPK_PK_N - 1) AS SINGLE, spkPkInc(0 TO SPK_PK_N - 1) AS SINGLE
DIM SHARED spkPkKey(0 TO SPK_PK_N - 1) AS STRING
' Voices (#623): named pitch shifts in semitones, the voice.<id> keys of speech.ini (read by speechcfg.bas).
' The shift belongs to the queued line: SPK_SayReset puts it back to 0, the default voice.
CONST SPK_VOICE_MAX = 16
CONST SPK_VOICE_LO = -8
CONST SPK_VOICE_HI = 8
DIM SHARED spkVoiceN AS INTEGER
DIM SHARED spkVoiceId(0 TO SPK_VOICE_MAX - 1) AS STRING, spkVoiceSemi(0 TO SPK_VOICE_MAX - 1) AS SINGLE
DIM SHARED spkVoiceShift AS SINGLE
DIM SHARED spkStepPrev AS SINGLE, spkStepCur AS SINGLE  ' GL with glide pitch: the step slid from, and this phoneme's
' Per-phoneme state SPK_BuildWave sets for SPK_AdvanceOne
DIM SHARED spkCurLv AS INTEGER, spkCurVar AS INTEGER
DIM SHARED spkFadeIn AS INTEGER, spkFadeOut AS INTEGER  ' GL: edge fades still applied (0 = joined to a voiced neighbour)
DIM SHARED spkGlIn AS LONG, spkGlOut AS LONG            ' GL: glide lengths in samples (0 = none)
DIM SHARED spkGainA AS SINGLE, spkGainB AS SINGLE       ' level glided from, and this phoneme's own level
DIM SHARED spkRelAt AS LONG                             ' stops/affricates: sample of the release
DIM SHARED spkNasal AS INTEGER, spkLpY AS SINGLE, spkLpInit AS INTEGER, spkNasC AS SINGLE, spkVfK AS SINGLE
DIM SHARED spkGLIDE AS LONG, spkBURST AS LONG, spkBURSTV AS LONG, spkKmGap AS LONG, spkKmLen AS LONG, spkGvLen AS LONG
DIM SHARED spkKLv AS SINGLE, spkKmOn AS INTEGER   ' #487: K burst level factor, extra transients on
DIM SHARED spkAspPl AS SINGLE   ' #504: weight of the burst resonator added to the aspiration (proto_t_aspiration)
DIM SHARED spkGLv AS SINGLE, spkGVot AS LONG   ' #519: B D G burst level factor; samples the voicing after G's release fades in over (0 none)
' Two-pole noise resonators per phoneme (BU, FR), coefficients from SAMPLE_RATE at SPK_Init
DIM SHARED spkRsA1(0 TO 39) AS SINGLE, spkRsA2(0 TO 39) AS SINGLE, spkRsG(0 TO 39) AS SINGLE
DIM SHARED spkRA1 AS SINGLE, spkRA2 AS SINGLE, spkRG AS SINGLE, spkRY1 AS SINGLE, spkRY2 AS SINGLE
DIM SHARED spkSbOn AS INTEGER, spkSbHB(0 TO 1) AS SINGLE, spkSbHA1(0 TO 1) AS SINGLE, spkSbHA2(0 TO 1) AS SINGLE
DIM SHARED spkSbB AS SINGLE, spkSbA1 AS SINGLE, spkSbA2 AS SINGLE, spkSbX1 AS SINGLE, spkSbX2 AS SINGLE, spkSbY1 AS SINGLE, spkSbY2 AS SINGLE
DIM SHARED spkSbPk AS SINGLE, spkSbFl AS SINGLE
DIM SHARED spkWavePhase AS SINGLE  ' position in wavetable [0, SPK_WAVE_LEN)
DIM SHARED spkWaveStep  AS SINGLE  ' samples advanced per audio sample
' F3 formant, previous-phoneme tracking, fricative HP filter
DIM SHARED spkF3(0 TO 39) AS SINGLE
DIM SHARED spkDiEnd(0 TO 39) AS INTEGER  ' diphthong glide target (-1 = monophthong)
DIM SHARED spkVdK(0 TO 39) AS SINGLE    ' #479: stressed vowel length factor (proto_vowel_durations)
DIM SHARED spkDiHold(0 TO 39) AS SINGLE ' #479: steady onset fraction of a diphthong (proto_diphthong_onset)
' Speech speed: per-class duration multipliers set by SPK_SetSpeed. Speeding up
' compresses pauses most and consonants least -- consonants carry most of the
' intelligibility in this formant synth, so they must stay long enough to hear.
DIM SHARED spkScaleSil  AS SINGLE
DIM SHARED spkScaleVow  AS SINGLE
DIM SHARED spkScaleCons AS SINGLE
DIM SHARED spkTimeScale AS INTEGER     ' synth samples per output sample: 1 normal, 5 = crawl fast-forward

' Narration speed presets (settingNarrSpeed 1..3); k = speed factor vs. the natural table
CONST SPK_SPEED_SLOW   = 1.49
CONST SPK_SPEED_NORMAL = 1.76
CONST SPK_SPEED_FAST   = 2.09
DIM SHARED spkPrevPhoneID AS INTEGER
DIM SHARED spkHpCoeff AS SINGLE
DIM SHARED spkHpX1    AS SINGLE
DIM SHARED spkHpY1    AS SINGLE

CONST SPK_MAX_WORDS = 128
DIM SHARED spkWordStart(0 TO SPK_MAX_WORDS - 1) AS INTEGER
DIM SHARED spkWordEnd(0 TO SPK_MAX_WORDS - 1) AS INTEGER
DIM SHARED spkWordText$(0 TO SPK_MAX_WORDS - 1)
DIM SHARED spkWordOcc(0 TO SPK_MAX_WORDS - 1) AS INTEGER  ' 0-based occurrence index of this word among same-text words
DIM SHARED spkWordCount AS INTEGER
DIM SHARED spkSpelled AS STRING      ' the words of the last SPK_Say not in the dictionary (spelled out letter by letter), space-separated

' Synthesis tables as data (#440): every value comes from assets/config/speech_formants.ini, which
' SPK_Init reads (SPK_FmRead%) and SPK_FormantsLoad% / SPK_FormantsLoadFile% override at run time.
' spkFm holds them as Double, the type of the literals they replaced, so the voice is bit for bit
' the one from before. Per-phoneme keys come first, then the scalars.
CONST SPK_FM_NV = 29            ' phonemes 0-28 (AA to G) have formants
CONST SPK_FM_F1 = 0             ' + phoneme: F1, F2, F3 (Hz)
CONST SPK_FM_F2 = 29
CONST SPK_FM_F3 = 58
CONST SPK_FM_NOISEPH = "P B T D K G S Z SH ZH CH JH"   ' phonemes with a noise resonator
CONST SPK_FM_NFC = 87           ' + slot in SPK_FM_NOISEPH: resonator centre (Hz)
CONST SPK_FM_NBW = 99           ' + slot: resonator bandwidth (Hz)
CONST SPK_FM_HPPH = "DH V Z ZH F S SH TH HH P T K"     ' phonemes with a high-pass noise coefficient
CONST SPK_FM_HP = 111           ' + slot in SPK_FM_HPPH
CONST SPK_FM_SCALAR = 123       ' the scalars below, in the order of SPK_FmScalarKey$
CONST SPK_FM_Q1 = 123, SPK_FM_Q2 = 124, SPK_FM_Q3 = 125, SPK_FM_F3W = 126
CONST SPK_FM_F4 = 127, SPK_FM_F4Q = 128, SPK_FM_F4L = 129
CONST SPK_FM_LN = 130, SPK_FM_LNQ = 131, SPK_FM_LND = 132
CONST SPK_FM_DUR = 133          ' + 0..9: vowel unstressed/primary/secondary, sonorant, voiced fricative,
'                                 voiced stop, voiceless fricative, voiceless stop, affricate, silence
CONST SPK_FM_RELPTK = 143, SPK_FM_RELBDG = 144, SPK_FM_RELAFF = 145
CONST SPK_FM_FADE = 146, SPK_FM_GLIDE = 147, SPK_FM_BURST = 148, SPK_FM_BURSTV = 149
CONST SPK_FM_GVOW = 150, SPK_FM_GNAS = 151, SPK_FM_GLIQ = 152, SPK_FM_GVST = 153, SPK_FM_NASLP = 154
CONST SPK_FM_LVFB = 155, SPK_FM_LVFN = 156, SPK_FM_LZN = 157, SPK_FM_LFN = 158, SPK_FM_LSN = 159
CONST SPK_FM_LSHN = 160, SPK_FM_LVB = 161, SPK_FM_LVBU = 162, SPK_FM_LBU = 163, SPK_FM_LBUD = 164
CONST SPK_FM_LASP = 165, SPK_FM_LASPD = 166, SPK_FM_LAFN = 167, SPK_FM_LJHV = 168, SPK_FM_LAFO = 169
CONST SPK_FM_LOUT = 170
CONST SPK_FM_N = 171
DIM SHARED spkFm(0 TO SPK_FM_N - 1) AS DOUBLE      ' current values
DIM SHARED spkFmDef(0 TO SPK_FM_N - 1) AS DOUBLE   ' the shipped (embedded) values
DIM SHARED spkFmKey(0 TO SPK_FM_N - 1) AS STRING
DIM SHARED spkFmLo(0 TO SPK_FM_N - 1) AS DOUBLE, spkFmHi(0 TO SPK_FM_N - 1) AS DOUBLE
DIM SHARED spkFmErr AS STRING                      ' "" or why the last read of a formants ini failed
DIM SHARED spkHpK(0 TO 39) AS DOUBLE               ' one-pole high-pass coefficient per phoneme
DIM SHARED spkPhErr AS STRING                      ' SPK_SayPhones: "" or the first token it did not know

' ============================================================
SUB SPK_Init()
    ' the synthesis tables (assets/config/speech_formants.ini, embedded as SPKFORMANTS); spkFmErr says why on failure
    SPK_FmDefine
    IF SPK_FmRead%(_EMBEDDED$("SPKFORMANTS"), -1) = 0 THEN spkFmErr = "speech_formants.ini: " + spkFmErr

    ' Letter-name phoneme sequences (for unknown-word fallback)
    spkLetterSeq(0)  = "EY1"                   ' A
    spkLetterSeq(1)  = "B IY1"                 ' B
    spkLetterSeq(2)  = "S IY1"                 ' C
    spkLetterSeq(3)  = "D IY1"                 ' D
    spkLetterSeq(4)  = "IY1"                   ' E
    spkLetterSeq(5)  = "EH1 F"                 ' F
    spkLetterSeq(6)  = "JH IY1"               ' G
    spkLetterSeq(7)  = "EY1 CH"               ' H
    spkLetterSeq(8)  = "AY1"                   ' I
    spkLetterSeq(9)  = "JH EY1"               ' J
    spkLetterSeq(10) = "K EY1"                ' K
    spkLetterSeq(11) = "EH1 L"                ' L
    spkLetterSeq(12) = "EH1 M"                ' M
    spkLetterSeq(13) = "EH1 N"                ' N
    spkLetterSeq(14) = "OW1"                   ' O
    spkLetterSeq(15) = "P IY1"                ' P
    spkLetterSeq(16) = "K Y UW1"              ' Q
    spkLetterSeq(17) = "AA1 R"                ' R
    spkLetterSeq(18) = "EH1 S"                ' S
    spkLetterSeq(19) = "T IY1"                ' T
    spkLetterSeq(20) = "Y UW1"                ' U
    spkLetterSeq(21) = "V IY1"                ' V
    spkLetterSeq(22) = "D AH0 B AH0 L Y UW1" ' W
    spkLetterSeq(23) = "EH1 K S"              ' X
    spkLetterSeq(24) = "W AY1"                ' Y
    spkLetterSeq(25) = "Z IY1"                ' Z

    ' Diphthong glide targets: blend from onset wavetable to target vowel over phoneme duration
    DIM spkDiI AS INTEGER
    FOR spkDiI = 0 TO 39 : spkDiEnd(spkDiI) = -1 : NEXT spkDiI
        spkDiEnd(SPK_AY) = SPK_IY   ' /aɪ/ bite, like, right → AA onset → IY
        spkDiEnd(SPK_EY) = SPK_IY   ' /eɪ/ say, face, space → EH onset → IY
        spkDiEnd(SPK_OW) = SPK_UW   ' /oʊ/ go, know, those  → AO onset → UW
        spkDiEnd(SPK_AW) = SPK_UH   ' /aʊ/ out, down, power → AA onset → UH
        spkDiEnd(SPK_OY) = SPK_IY   ' /ɔɪ/ boy, point, void → AO onset → IY
    ' #479 intrinsic durations in ms, a starting point after Peterson & Lehiste (1960), tuned with the critic
    FOR spkDiI = 0 TO 39 : spkVdK(spkDiI) = 1 : spkDiHold(spkDiI) = 0 : NEXT spkDiI
        SPK_VdSet SPK_IY, 240 : SPK_VdSet SPK_IH, 180 : SPK_VdSet SPK_EY, 270 : SPK_VdSet SPK_EH, 200
        SPK_VdSet SPK_AE, 330 : SPK_VdSet SPK_AA, 260 : SPK_VdSet SPK_AO, 310 : SPK_VdSet SPK_OW, 260
        SPK_VdSet SPK_UH, 200 : SPK_VdSet SPK_UW, 260 : SPK_VdSet SPK_AH, 230 : SPK_VdSet SPK_ER, 260
        SPK_VdSet SPK_AY, 350 : SPK_VdSet SPK_AW, 380 : SPK_VdSet SPK_OY, 370
        spkDiHold(SPK_AY) = SPK_DIH_HOLD : spkDiHold(SPK_AW) = SPK_DIH_HOLD : spkDiHold(SPK_OY) = SPK_DIH_HOLD

        spkLvF0(0) = 92.5 : spkLvF0(1) = 98 : spkLvF0(2) = 104 : spkLvF0(3) = 110
        spkLvF0(4) = 116.5 : spkLvF0(5) = 123 : spkLvF0(6) = 130 : spkLvF0(7) = 138
        spkLvF0(8) = 146 : spkLvF0(9) = 155 : spkLvF0(10) = 164 : spkLvF0(11) = 174
        FOR spkDiI = 0 TO SPK_FX_N - 1 : spkFx(spkDiI) = -1 : NEXT spkDiI
        spkFx(SPK_FX_IN) = 0   ' phrase intonation off by default: per-syllable stress pitch (110/130/155 Hz)
        spkPrDef(SPK_PR_HH) = -1 : spkPrDef(SPK_PR_BDG) = -1 : spkPrDef(SPK_PR_ASP) = -1 : spkPrDef(SPK_PR_NAS) = 0
        spkPrDef(SPK_PR_TR) = -1 : spkPrDef(SPK_PR_VF) = -1 : spkPrDef(SPK_PR_AF) = -1 : spkPrDef(SPK_PR_SB) = -1
        spkPrDef(SPK_PR_NGO) = -1 : spkPrDef(SPK_PR_NLP) = -1 : spkPrDef(SPK_PR_VEL) = -1
        spkPrDef(SPK_PR_VB) = -1 : spkPrDef(SPK_PR_VST) = -1
        spkPrDef(SPK_PR_VD) = -1 : spkPrDef(SPK_PR_DIH) = -1
        spkPrDef(SPK_PR_KC) = -1 : spkPrDef(SPK_PR_KM) = -1
        spkPrDef(SPK_PR_TASP) = -1
        spkPrDef(SPK_PR_GC) = -1 : spkPrDef(SPK_PR_GV) = -1
        FOR spkDiI = 0 TO SPK_PR_N - 1 : spkProto(spkDiI) = spkPrDef(spkDiI) : NEXT spkDiI
        SPK_PkDefine SPK_PK_STEP, "step_semitones", 1, 0.25, 4, 0.25
        SPK_PkDefine SPK_PK_DECL, "declination_per_word", 0.25, 0, 1.5, 0.05
        SPK_PkDefine SPK_PK_ACC, "accent_semitones", 1.5, 0, 6, 0.5
        SPK_PkDefine SPK_PK_NACC, "accents_per_phrase", 1, 0, 4, 1
        SPK_PkDefine SPK_PK_FALL, "final_fall_semitones", 3, 0, 8, 0.5
        SPK_PkDefine SPK_PK_RISE, "rise_semitones", 2, 0, 6, 0.5
        SPK_PkDefine SPK_PK_SPREAD, "stress_pitch_spread", 0, 0, 1, 0.1
        SPK_PkDefine SPK_PK_GPITCH, "glide_pitch", 0, 0, 1, 1
        SPK_PkDefine SPK_PK_LIQ, "liquid_glide", 2.5, 1, 3, 0.25
        SPK_PkDefine SPK_PK_LOUD, "stress_loudness_db", 2, 0, 6, 0.5

        spkTimeScale = 1 : spkVoiceShift = 0
        SPK_SetSpeed 1.0
        spkPhoneCount = 0 : spkPhoneIdx = 0 : spkSamplePos = 0 : spkClkIdx = 0 : spkClkPos = 0
        spkWavePhase = 0.0 : spkWaveStep = 0.0
        spkPrevPhoneID = SPK_SIL

        SPK_BuildAllWaves   ' pre-build all 40x3 wavetables before entering audio loop
        FOR spkDiI = 0 TO SPK_WAVE_LEN - 1 : spkTrSin(spkDiI) = SIN(6.283185307179586# * spkDiI / SPK_WAVE_LEN) : NEXT spkDiI
        SPK_LoadDict
    END SUB

    ' ============================================================
    ' Pre-build every phoneme wavetable at startup: 2 variants x 40 phonemes x SPK_NLV pitch steps.
    ' Called from SPK_Init before any audio fill loop starts.
    ' Doing this upfront keeps SPK_BuildWave (called per phoneme in the
    ' real-time audio path) down to a fast array copy instead of trig.
    ' Variant 0 at steps 3, 6 and 9 is the original math, unchanged; the rest use a sine lookup.
    ' ============================================================
    SUB SPK_BuildAllWaves()
        DIM baPhone AS INTEGER
        FOR baPhone = 0 TO 39 : SPK_BuildPhoneWaves baPhone : NEXT baPhone
    END SUB

    ' Every wavetable of one phoneme (both variants, every pitch step), from spkF1/F2/F3 and the
    ' table.* and L.notch* values: after changing one phoneme's formants only its tables need this.
    ' The Double locals stand where Double literals were, so the tables are the ones from before #440.
    SUB SPK_BuildPhoneWaves(bwPhone AS INTEGER)
        DIM bwLv AS INTEGER, bwVar AS INTEGER, bwK AS INTEGER, bwI AS INTEGER
        DIM bwF0 AS SINGLE, bwNotch AS SINGLE
        DIM bwPh AS SINGLE, bwS AS SINGLE, bwPk AS SINGLE
        DIM bwNH AS INTEGER, bwClassic AS INTEGER
        DIM bwGain(1 TO 255) AS SINGLE, bwSin(0 TO SPK_WAVE_LEN - 1) AS SINGLE

        FOR bwI = 0 TO SPK_WAVE_LEN - 1 : bwSin(bwI) = SIN(6.283185307179586# * bwI / SPK_WAVE_LEN) : NEXT bwI
        bwNotch = 0 : IF bwPhone = SPK_L THEN bwNotch = 1

        FOR bwVar = 0 TO 1
            FOR bwLv = 0 TO SPK_NLV - 1
                bwF0 = spkLvF0(bwLv)
                bwClassic = (bwVar = 0 AND (bwLv = 3 OR bwLv = 6 OR bwLv = 9))
                bwNH = SPK_HarmN%(bwVar, bwLv)
                SPK_HarmGains bwF0, spkF1(bwPhone), spkF2(bwPhone), spkF3(bwPhone), bwVar, bwNotch, bwNH, bwGain()
                FOR bwI = 0 TO SPK_WAVE_LEN - 1
                    bwS = 0.0
                    IF bwClassic THEN
                        bwPh = 6.2832 * bwI / SPK_WAVE_LEN
                        FOR bwK = 1 TO bwNH
                            bwS = bwS + SIN(bwK * bwPh) * bwGain(bwK)
                        NEXT bwK
                    ELSE
                        FOR bwK = 1 TO bwNH
                            bwS = bwS + bwSin((bwK * bwI) AND (SPK_WAVE_LEN - 1)) * bwGain(bwK)
                        NEXT bwK
                    END IF
                    spkWaveLib(bwVar, bwPhone, bwLv, bwI) = bwS
                NEXT bwI
                bwPk = 0.001
                FOR bwI = 0 TO SPK_WAVE_LEN - 1
                    IF ABS(spkWaveLib(bwVar, bwPhone, bwLv, bwI)) > bwPk THEN bwPk = ABS(spkWaveLib(bwVar, bwPhone, bwLv, bwI))
                NEXT bwI
                FOR bwI = 0 TO SPK_WAVE_LEN - 1
                    spkWaveLib(bwVar, bwPhone, bwLv, bwI) = spkWaveLib(bwVar, bwPhone, bwLv, bwI) / bwPk
                NEXT bwI
            NEXT bwLv
        NEXT bwVar
    END SUB

    ' Harmonics in a table of variant hnVar at pitch step hnLv: 32, or the bright ones up to ~5 kHz.
    FUNCTION SPK_HarmN%(hnVar AS INTEGER, hnLv AS INTEGER)
        DIM hnTop AS SINGLE, hnNH AS INTEGER
        IF hnVar = 0 THEN
            hnNH = 32
        ELSE
            hnTop = 0.45 * SAMPLE_RATE : IF hnTop > 5000 THEN hnTop = 5000
            hnNH = INT(hnTop / spkLvF0(hnLv)) : IF hnNH > 255 THEN hnNH = 255
            IF hnNH < 1 THEN hnNH = 1
        END IF
        SPK_HarmN% = hnNH
    END FUNCTION

    ' The level of each harmonic 1..hgNH of pitch hgF0 under peaks at hgF1-hgF3 (the table.* values), the
    ' bright tables' F4 for variant 1, and L's notch at weight hgNotch (1 for L, 0 for anything else).
    SUB SPK_HarmGains(hgF0 AS SINGLE, hgF1 AS SINGLE, hgF2 AS SINGLE, hgF3 AS SINGLE, hgVar AS INTEGER, hgNotch AS SINGLE, hgNH AS INTEGER, hgGain() AS SINGLE)
        DIM hgK AS INTEGER
        DIM hgHf AS SINGLE, hgR1 AS SINGLE, hgR2 AS SINGLE, hgR3 AS SINGLE, hgR4 AS SINGLE
        DIM hgG1 AS SINGLE, hgG2 AS SINGLE, hgG3 AS SINGLE, hgG4 AS SINGLE, hgG AS SINGLE
        DIM hgRa AS SINGLE, hgGa AS SINGLE  ' anti-resonance (L lateral notch)
        DIM hgQ1 AS DOUBLE, hgQ2 AS DOUBLE, hgQ3 AS DOUBLE, hgW3 AS DOUBLE
        DIM hgF4 AS DOUBLE, hgQ4 AS DOUBLE, hgL4 AS DOUBLE, hgFn AS DOUBLE, hgQn AS DOUBLE, hgDn AS DOUBLE
        hgQ1 = spkFm(SPK_FM_Q1) : hgQ2 = spkFm(SPK_FM_Q2) : hgQ3 = spkFm(SPK_FM_Q3) : hgW3 = spkFm(SPK_FM_F3W)
        hgF4 = spkFm(SPK_FM_F4) : hgQ4 = spkFm(SPK_FM_F4Q) : hgL4 = spkFm(SPK_FM_F4L)
        hgFn = spkFm(SPK_FM_LN) : hgQn = spkFm(SPK_FM_LNQ) : hgDn = spkFm(SPK_FM_LND)
        FOR hgK = 1 TO hgNH
            hgHf = hgK * hgF0
            IF hgF1 > 0 THEN
                hgR1 = hgHf / hgF1
                hgG1 = 1.0 / SQR(1.0 + hgQ1*hgQ1*(hgR1 - 1.0/hgR1)*(hgR1 - 1.0/hgR1))
            ELSE
                hgG1 = 0.5
            END IF
            IF hgF2 > 0 THEN
                hgR2 = hgHf / hgF2
                hgG2 = 1.0 / SQR(1.0 + hgQ2*hgQ2*(hgR2 - 1.0/hgR2)*(hgR2 - 1.0/hgR2))
            ELSE
                hgG2 = 0.5
            END IF
            IF hgF3 > 0 THEN
                hgR3 = hgHf / hgF3
                hgG3 = 1.0 / SQR(1.0 + hgQ3*hgQ3*(hgR3 - 1.0/hgR3)*(hgR3 - 1.0/hgR3))
            ELSE
                hgG3 = 0.0
            END IF
            hgG = (hgG1 + hgG2 + hgG3 * hgW3) / hgK
            IF hgVar = 1 AND hgF1 > 0 THEN
                ' HB: a fixed F4 (3.5 kHz) for presence
                hgR4 = hgHf / hgF4
                hgG4 = 1.0 / SQR(1.0 + hgQ4*hgQ4*(hgR4 - 1.0/hgR4)*(hgR4 - 1.0/hgR4))
                hgG = hgG + hgG4 * hgL4 / hgK
            END IF
            ' L: subtract an anti-resonance notch (~1800 Hz) for lateral quality
            IF hgNotch > 0 THEN
                hgRa = hgHf / hgFn
                hgGa = 1.0 / SQR(1.0 + hgQn*hgQn*(hgRa - 1.0/hgRa)*(hgRa - 1.0/hgRa))
                IF hgNotch >= 1 THEN
                    hgG = hgG - hgGa * hgDn
                ELSE
                    hgG = hgG - hgGa * hgDn * hgNotch
                END IF
                IF hgG < 0.0 THEN hgG = 0.0
            END IF
            hgGain(hgK) = hgG
        NEXT hgK
    END SUB

    ' ---- Formant transitions (#452) ----

    ' How far a consonant's onset moves toward the vowel next to it (locus equations: F2 at the onset is
    ' about slope * F2 of the vowel + a constant per place, after Sussman et al. 1991). 0 keeps the
    ' locus table's formants whatever the vowel; 1 would be the vowel's own. Alveolars move least, velars
    ' more, fronted before front vowels and backed before back ones. P T K stay at the locus: a fixed onset
    ' carries their place (pulled, P and K were recognised worse). Labials at 0.5, tuned on train (0.3-0.8).
    FUNCTION SPK_TrPull!(tpC AS INTEGER)
        SELECT CASE tpC
        CASE SPK_P, SPK_T, SPK_K : SPK_TrPull! = 0
        CASE SPK_B, SPK_F, SPK_V : SPK_TrPull! = 0.5
        CASE SPK_D, SPK_S, SPK_Z : SPK_TrPull! = 0.4
        CASE SPK_G : SPK_TrPull! = 0.7
        CASE ELSE : SPK_TrPull! = 0.5
        END SELECT
    END FUNCTION

    ' #475: the velar locus F2 next to a vowel with F2 vF2: fronted before front vowels, backed before back ones.
    FUNCTION SPK_VelF2!(vF2 AS SINGLE)
        DIM vfT AS SINGLE
        vfT = (vF2 - SPK_VEL_VLO) / (SPK_VEL_VHI - SPK_VEL_VLO)
        IF vfT < 0 THEN vfT = 0
        IF vfT > 1 THEN vfT = 1
        SPK_VelF2! = SPK_VEL_LO + vfT * (SPK_VEL_HI - SPK_VEL_LO)
    END FUNCTION

    ' #475: the stop whose locus marks a nasal's place (M B, N D, NG G), or -1.
    FUNCTION SPK_NasStop%(nsPh AS INTEGER)
        SELECT CASE nsPh
        CASE SPK_M : SPK_NasStop% = SPK_B
        CASE SPK_N : SPK_NasStop% = SPK_D
        CASE SPK_NG : SPK_NasStop% = SPK_G
        CASE ELSE : SPK_NasStop% = -1
        END SELECT
    END FUNCTION

    ' #475: vowel ngV glides out toward nasal ngN's place (and ngN glides in from there).
    FUNCTION SPK_NgoOn%(ngV AS INTEGER, ngN AS INTEGER)
        SPK_NgoOn% = 0
        IF spkProto(SPK_PR_NGO) = 0 OR spkFx(SPK_FX_NL) = 0 OR spkFx(SPK_FX_GL) = 0 OR spkProto(SPK_PR_TR) = 0 THEN EXIT FUNCTION
        IF ngV < SPK_AA OR ngV > SPK_UW THEN EXIT FUNCTION
        SPK_NgoOn% = (SPK_NasStop%(ngN) >= 0)
    END FUNCTION

    ' Knot tkI at sample tkPos: phoneme tkA's formants, or (tkT > 0) part of the way to tkB's (a diphthong).
    SUB SPK_TrKnot(tkI AS INTEGER, tkPos AS LONG, tkA AS INTEGER, tkB AS INTEGER, tkT AS SINGLE)
        DIM tkNa AS SINGLE, tkNb AS SINGLE
        tkNa = 0 : IF tkA = SPK_L THEN tkNa = 1
        spkTrKp(tkI) = tkPos : spkTrKl(tkI) = tkA
        spkTrKf(tkI, 0) = spkF1(tkA) : spkTrKf(tkI, 1) = spkF2(tkA) : spkTrKf(tkI, 2) = spkF3(tkA) : spkTrKf(tkI, 3) = tkNa
        IF tkT <= 0 OR tkB < 0 THEN EXIT SUB
        IF tkT >= 1 THEN SPK_TrKnot tkI, tkPos, tkB, -1, 0 : EXIT SUB
        tkNb = 0 : IF tkB = SPK_L THEN tkNb = 1
        spkTrKl(tkI) = -1
        spkTrKf(tkI, 0) = spkF1(tkA) + tkT * (spkF1(tkB) - spkF1(tkA))
        spkTrKf(tkI, 1) = spkF2(tkA) + tkT * (spkF2(tkB) - spkF2(tkA))
        spkTrKf(tkI, 2) = spkF3(tkA) + tkT * (spkF3(tkB) - spkF3(tkA))
        spkTrKf(tkI, 3) = tkNa + tkT * (tkNb - tkNa)
    END SUB

    ' Knot tlI at sample tlPos: the onset of consonant tlC next to the formants of knot tlV. F1 stays at
    ' the locus table's (low, as at a closure; not after P T K, below); F2 and F3 are pulled toward the vowel by SPK_TrPull!.
    SUB SPK_TrLocusKnot(tlI AS INTEGER, tlPos AS LONG, tlC AS INTEGER, tlV AS INTEGER)
        DIM tlLo AS INTEGER, tlA AS SINGLE
        tlLo = SPK_Locus%(tlC) : tlA = SPK_TrPull!(tlC)
        spkTrKp(tlI) = tlPos : spkTrKl(tlI) = -1
        spkTrKf(tlI, 0) = spkF1(tlLo)
        spkTrKf(tlI, 2) = spkF3(tlLo) + tlA * (spkTrKf(tlV, 2) - spkF3(tlLo))
        IF spkProto(SPK_PR_VEL) AND tlC = SPK_G THEN
            spkTrKf(tlI, 1) = SPK_VelF2!(spkTrKf(tlV, 1))
        ELSE
            spkTrKf(tlI, 1) = spkF2(tlLo) + tlA * (spkTrKf(tlV, 1) - spkF2(tlLo))
        END IF
        spkTrKf(tlI, 3) = 0
        ' #461: after an aspirated P T K, voicing starts at the vowel's F1 (F1 cutback): a low F1 at voice
        ' onset is a voiced-stop cue, and K was heard as G. The knot at sample 0 is the onset of a glide in.
        IF tlPos = 0 AND (tlC = SPK_P OR tlC = SPK_T OR tlC = SPK_K) THEN spkTrKf(tlI, 0) = spkTrKf(tlV, 0)
    END SUB

    ' Keyframes between two knots: one per formant bandwidth moved (each peak then overlaps the next
    ' table's, so the crossfade reads as one moving peak), at most SPK_TR_STEPS, at least SPK_TR_MINSEG
    ' samples apart.
    FUNCTION SPK_TrSteps%(tsA AS INTEGER, tsB AS INTEGER)
        DIM tsK AS INTEGER, tsN AS SINGLE, tsW AS SINGLE, tsM AS SINGLE, tsQ AS SINGLE, tsS AS LONG
        tsN = 0
        FOR tsK = 0 TO 2
            SELECT CASE tsK
            CASE 0 : tsQ = spkFm(SPK_FM_Q1)
            CASE 1 : tsQ = spkFm(SPK_FM_Q2)
            CASE ELSE : tsQ = spkFm(SPK_FM_Q3)
            END SELECT
            tsM = 0.5 * (spkTrKf(tsA, tsK) + spkTrKf(tsB, tsK))
            IF tsM > 0 THEN
                tsW = ABS(spkTrKf(tsB, tsK) - spkTrKf(tsA, tsK)) * tsQ / tsM
                IF tsW > tsN THEN tsN = tsW
            END IF
        NEXT tsK
        tsS = INT(tsN + 0.999)
        IF tsS > SPK_TR_STEPS THEN tsS = SPK_TR_STEPS
        IF tsS > (spkTrKp(tsB) - spkTrKp(tsA)) \ SPK_TR_MINSEG THEN tsS = (spkTrKp(tsB) - spkTrKp(tsA)) \ SPK_TR_MINSEG
        IF tsS < 1 THEN tsS = 1
        SPK_TrSteps% = tsS
    END FUNCTION

    ' The keyframes from knots 0..tpN-1 (a knot at the same sample as the one before starts nothing),
    ' then the first two tables.
    SUB SPK_TrPlan(tpN AS INTEGER)
        DIM tpK AS INTEGER, tpJ AS INTEGER, tpS AS INTEGER, tpC AS INTEGER, tpT AS SINGLE
        spkTrN = 0
        FOR tpK = 0 TO tpN - 2
            IF spkTrKp(tpK + 1) > spkTrKp(tpK) THEN
                tpS = SPK_TrSteps%(tpK, tpK + 1)
                FOR tpJ = 0 TO tpS - 1
                    tpT = tpJ / tpS
                    spkTrPos(spkTrN) = spkTrKp(tpK) + (spkTrKp(tpK + 1) - spkTrKp(tpK)) * tpJ \ tpS
                    FOR tpC = 0 TO 3 : spkTrF(spkTrN, tpC) = spkTrKf(tpK, tpC) + tpT * (spkTrKf(tpK + 1, tpC) - spkTrKf(tpK, tpC)) : NEXT tpC
                    spkTrLib(spkTrN) = -1 : IF tpJ = 0 THEN spkTrLib(spkTrN) = spkTrKl(tpK)
                    spkTrN = spkTrN + 1
                NEXT tpJ
            END IF
        NEXT tpK
        spkTrPos(spkTrN) = spkTrKp(tpN - 1)
        FOR tpC = 0 TO 3 : spkTrF(spkTrN, tpC) = spkTrKf(tpN - 1, tpC) : NEXT tpC
        spkTrLib(spkTrN) = spkTrKl(tpN - 1)
        spkTrN = spkTrN + 1
        spkTrSeg = 0 : spkTrCur = 0
        SPK_TrKeyTable 0, 0
        IF spkTrN > 1 THEN SPK_TrKeyTable 1, 1
        spkTrOn = (spkTrN > 1)
    END SUB

    ' Table slot ttSlot (0 or 1) for pitch step spkTrLv, variant spkTrVar: a copy of phoneme ttLib's library
    ' table, or (ttLib < 0) built from formants ttF1-ttF3 and L notch weight ttNotch the way the library
    ' tables are (odd symmetry halves the sums; normalised to a peak of 1).
    SUB SPK_TrTable(ttSlot AS INTEGER, ttLib AS INTEGER, ttF1 AS SINGLE, ttF2 AS SINGLE, ttF3 AS SINGLE, ttNotch AS SINGLE)
        DIM ttI AS INTEGER, ttK AS INTEGER, ttNH AS INTEGER, ttS AS SINGLE, ttPk AS SINGLE
        DIM ttGain(1 TO 255) AS SINGLE
        IF ttLib >= 0 THEN
            FOR ttI = 0 TO SPK_WAVE_LEN - 1 : spkTrTab(ttSlot, ttI) = spkWaveLib(spkTrVar, ttLib, spkTrLv, ttI) : NEXT ttI
            EXIT SUB
        END IF
        ttNH = SPK_HarmN%(spkTrVar, spkTrLv)
        SPK_HarmGains spkLvF0(spkTrLv), ttF1, ttF2, ttF3, spkTrVar, ttNotch, ttNH, ttGain()
        ttPk = 0.001
        spkTrTab(ttSlot, 0) = 0 : spkTrTab(ttSlot, SPK_WAVE_LEN \ 2) = 0
        FOR ttI = 1 TO SPK_WAVE_LEN \ 2 - 1
            ttS = 0.0
            FOR ttK = 1 TO ttNH
                ttS = ttS + spkTrSin((ttK * ttI) AND (SPK_WAVE_LEN - 1)) * ttGain(ttK)
            NEXT ttK
            spkTrTab(ttSlot, ttI) = ttS : spkTrTab(ttSlot, SPK_WAVE_LEN - ttI) = -ttS
            IF ABS(ttS) > ttPk THEN ttPk = ABS(ttS)
        NEXT ttI
        FOR ttI = 0 TO SPK_WAVE_LEN - 1 : spkTrTab(ttSlot, ttI) = spkTrTab(ttSlot, ttI) / ttPk : NEXT ttI
    END SUB

    SUB SPK_TrKeyTable(tkSlot AS INTEGER, tkKey AS INTEGER)
        SPK_TrTable tkSlot, spkTrLib(tkKey), spkTrF(tkKey, 0), spkTrF(tkKey, 1), spkTrF(tkKey, 2), spkTrF(tkKey, 3)
    END SUB

    ' Playback reached the next keyframe: its table becomes the current one, the one after it is built.
    SUB SPK_TrStep()
        spkTrSeg = spkTrSeg + 1 : spkTrCur = 1 - spkTrCur
        IF spkTrSeg + 1 < spkTrN THEN SPK_TrKeyTable 1 - spkTrCur, spkTrSeg + 1
    END SUB

    ' The buzz at the current sample: the two keyframe tables in play, crossfaded by the position between them.
    FUNCTION SPK_TrBuzz!(tbI AS INTEGER, tbN AS INTEGER, tbF AS SINGLE)
        DIM tbD AS LONG, tbT AS SINGLE, tbA AS SINGLE, tbB AS SINGLE, tbO AS INTEGER
        DO WHILE spkTrSeg + 2 < spkTrN
            IF spkSamplePos < spkTrPos(spkTrSeg + 1) THEN EXIT DO
            SPK_TrStep
        LOOP
        tbD = spkTrPos(spkTrSeg + 1) - spkTrPos(spkTrSeg)
        tbT = 0 : IF tbD > 0 THEN tbT = (spkSamplePos - spkTrPos(spkTrSeg)) / tbD
        IF tbT < 0 THEN tbT = 0
        IF tbT > 1 THEN tbT = 1
        tbO = 1 - spkTrCur
        tbA = spkTrTab(spkTrCur, tbI) + tbF * (spkTrTab(spkTrCur, tbN) - spkTrTab(spkTrCur, tbI))
        tbB = spkTrTab(tbO, tbI) + tbF * (spkTrTab(tbO, tbN) - spkTrTab(tbO, tbI))
        SPK_TrBuzz! = tbA + tbT * (tbB - tbA)
    END FUNCTION

    ' Set up this phoneme's transitions (SPK_BuildWave, after its glides are planned): a vowel or sonorant
    ' gets a formant track over its glide in, its diphthong glide and its glide out; B D G with the release
    ' prototype one from the onset at the release into the next sound.
    SUB SPK_TrSetup(trPh AS INTEGER, trNx AS INTEGER, trDur AS LONG, trVar AS INTEGER, trLv AS INTEGER)
        DIM trN AS INTEGER, trEnd AS INTEGER, trT AS SINGLE, trPrevEnd AS INTEGER, trHold AS LONG
        spkTrVar = trVar : spkTrLv = trLv
        IF SPK_IsSon%(trPh) THEN
            trEnd = spkDiEnd(trPh)
            IF spkGlIn = 0 AND spkGlOut = 0 AND trEnd < 0 THEN EXIT SUB
            trN = 0
            IF spkGlIn > 0 THEN
                SPK_TrKnot 1, 0, trPh, -1, 0   ' the vowel's onset, for the locus pull
                IF SPK_IsSon%(spkPrevPhoneID) THEN
                    trPrevEnd = spkDiEnd(spkPrevPhoneID) : IF trPrevEnd < 0 THEN trPrevEnd = spkPrevPhoneID
                    SPK_TrKnot 0, 0, trPrevEnd, -1, 0
                    IF SPK_NgoOn%(spkPrevPhoneID, trPh) THEN
                        ' #475: from the place locus the vowel glided out to
                        SPK_TrKnot 1, 0, trPrevEnd, -1, 0
                        SPK_TrLocusKnot 0, 0, SPK_NasStop%(trPh), 1
                    END IF
                ELSE
                    SPK_TrLocusKnot 0, 0, spkPrevPhoneID, 1
                END IF
                trT = SPK_DiT!(trPh, spkGlIn / trDur)
                SPK_TrKnot 1, spkGlIn, trPh, trEnd, trT
                trN = 2
            ELSE
                SPK_TrKnot 0, 0, trPh, -1, 0
                trN = 1
            END IF
            IF trEnd >= 0 AND spkProto(SPK_PR_DIH) AND spkDiHold(trPh) > 0 THEN
                ' #479: the onset held to here, then the glide to the target
                trHold = CLNG(trDur * spkDiHold(trPh))
                IF trHold > spkTrKp(trN - 1) AND trHold < trDur - spkGlOut THEN SPK_TrKnot trN, trHold, trPh, -1, 0 : trN = trN + 1
            END IF
            IF spkGlOut > 0 THEN
                trT = SPK_DiT!(trPh, (trDur - spkGlOut) / trDur)
                SPK_TrKnot trN, trDur - spkGlOut, trPh, trEnd, trT
                trN = trN + 1
                IF SPK_NgoOn%(trPh, trNx) THEN
                    SPK_TrLocusKnot trN, trDur, SPK_NasStop%(trNx), trN - 1
                ELSE
                    SPK_TrLocusKnot trN, trDur, trNx, trN - 1
                END IF
                trN = trN + 1
            ELSE
                SPK_TrKnot trN, trDur, trPh, trEnd, 1
                trN = trN + 1
            END IF
            SPK_TrPlan trN
        ELSEIF spkPrRel THEN
            SPK_TrKnot 1, trDur, trNx, -1, 0
            SPK_TrLocusKnot 0, spkRelAt, trPh, 1
            SPK_TrPlan 2
        END IF
    END SUB

    ' A two-pole noise resonator for phoneme srPh: centre srFc Hz, bandwidth srBw Hz at the synthesis
    ' rate, gain set so white noise keeps its power.
    SUB SPK_SetReso(srPh AS INTEGER, srFc AS SINGLE, srBw AS SINGLE)
        DIM srA1 AS DOUBLE, srA2 AS DOUBLE, srG AS DOUBLE
        SPK_ResoCoef srFc, srBw, srA1, srA2, srG
        spkRsA1(srPh) = srA1 : spkRsA2(srPh) = srA2 : spkRsG(srPh) = srG
    END SUB

    SUB SPK_ResoCoef(rcFc AS SINGLE, rcBw AS SINGLE, rcA1 AS DOUBLE, rcA2 AS DOUBLE, rcG AS DOUBLE)
        DIM rcR AS DOUBLE, rcW AS DOUBLE, rcP AS DOUBLE
        IF rcFc > 0.42 * SAMPLE_RATE THEN rcFc = 0.42 * SAMPLE_RATE
        rcR = EXP(-3.141592653589793# * rcBw / SAMPLE_RATE)
        rcW = 6.283185307179586# * rcFc / SAMPLE_RATE
        rcA1 = 2# * rcR * COS(rcW) : rcA2 = rcR * rcR
        rcP = (1# + rcA2) / ((1# - rcA2) * ((1# + rcA2) * (1# + rcA2) - rcA1 * rcA1))
        rcG = 1# / SQR(rcP)
    END SUB

    ' Prototypes HH and P T K (#447): three noise resonators at the F1-F3 of the sound after (a vowel
    ' or sonorant; anything else leaves spkPrOn off and the shipped noise plays).
    SUB SPK_PrVowelNoise(pvPh AS INTEGER)
        DIM pvK AS INTEGER, pvFc AS SINGLE, pvBw AS SINGLE, pvA1 AS DOUBLE, pvA2 AS DOUBLE, pvG AS DOUBLE, pvT AS SINGLE
        IF SPK_IsSon%(pvPh) = 0 THEN EXIT SUB
        pvT = SPK_VoiceTract!(spkVoiceShift)   ' whispered through the same vocal tract the voice has (#623)
        FOR pvK = 0 TO 2
            SELECT CASE pvK
            CASE 0 : pvFc = spkF1(pvPh) : pvBw = 250 : spkPrW(pvK) = 0.5
            CASE 1 : pvFc = spkF2(pvPh) : pvBw = 300 : spkPrW(pvK) = 0.7
            CASE ELSE : pvFc = spkF3(pvPh) : pvBw = 350 : spkPrW(pvK) = 0.5
            END SELECT
            SPK_ResoCoef pvFc * pvT, pvBw, pvA1, pvA2, pvG
            spkPrA1(pvK) = pvA1 : spkPrA2(pvK) = pvA2 : spkPrG(pvK) = pvG
            spkPrY1(pvK) = 0 : spkPrY2(pvK) = 0
        NEXT pvK
        spkPrOn = -1
    END SUB

    ' #487: K's burst with the K prototypes (BU on): a narrower, louder burst (KC), further transients (KM).
    SUB SPK_KSetup()
        DIM ksFc AS SINGLE, ksBw AS SINGLE, ksA1 AS DOUBLE, ksA2 AS DOUBLE, ksG AS DOUBLE
        IF spkProto(SPK_PR_KC) THEN
            ksFc = spkFm(SPK_FM_NFC + 4) : ksBw = SPK_KC_BW   ' slot 4 of SPK_FM_NOISEPH is K
            SPK_ResoCoef ksFc, ksBw, ksA1, ksA2, ksG
            spkRA1 = ksA1 : spkRA2 = ksA2 : spkRG = ksG : spkKLv = SPK_KC_LV
        END IF
        spkKmOn = spkProto(SPK_PR_KM)
    END SUB

    ' #504: T's aspiration before a vowel or sonorant (SPK_PrVowelNoise set up, proto_t_aspiration on): its F1-F3
    ' weighted toward F3, and T's burst resonator (still in spkRA1/spkRA2/spkRG) added, so the hiss is high.
    SUB SPK_TAspSetup()
        spkPrW(0) = SPK_TA_W1 : spkPrW(1) = SPK_TA_W2 : spkPrW(2) = SPK_TA_W3
        spkAspPl = SPK_TA_PL
    END SUB

    ' #475: the sound whose F2 places a velar burst: the vowel or sonorant after it (vvNx), else the one
    ' before (a diphthong's target), else -1.
    FUNCTION SPK_VelVowel%(vvNx AS INTEGER)
        SPK_VelVowel% = -1
        IF SPK_IsSon%(vvNx) THEN
            SPK_VelVowel% = vvNx
        ELSEIF SPK_IsSon%(spkPrevPhoneID) THEN
            SPK_VelVowel% = spkPrevPhoneID : IF spkDiEnd(spkPrevPhoneID) >= 0 THEN SPK_VelVowel% = spkDiEnd(spkPrevPhoneID)
        END IF
    END FUNCTION

    ' #519: G with the G prototypes (BU on). GC: the burst through a narrower resonator at the same centre
    ' (the velar locus F2 with proto_velar_locus and a sonorant next to it, else G.noise_fc), SPK_GC_LV times
    ' as loud. GV: the voicing after the release fades in over SPK_GV_LEN, so the burst comes first.
    SUB SPK_GSetup(gsNx AS INTEGER)
        DIM gsFc AS SINGLE, gsV AS INTEGER, gsA1 AS DOUBLE, gsA2 AS DOUBLE, gsG AS DOUBLE
        IF spkProto(SPK_PR_GC) THEN
            gsFc = spkFm(SPK_FM_NFC + 5)   ' slot 5 of SPK_FM_NOISEPH is G
            gsV = SPK_VelVowel%(gsNx)
            IF spkProto(SPK_PR_VEL) AND gsV >= 0 THEN gsFc = SPK_VelF2!(spkF2(gsV))
            SPK_ResoCoef gsFc, SPK_GC_BW, gsA1, gsA2, gsG
            spkRA1 = gsA1 : spkRA2 = gsA2 : spkRG = gsG : spkGLv = SPK_GC_LV
        END IF
        IF spkProto(SPK_PR_GV) THEN spkGVot = spkGvLen
    END SUB

    ' #475: G's burst resonator (in spkRA1/spkRA2/spkRG) centred on the velar locus F2 of the vowel or
    ' sonorant after it (else the one before); with neither the shipped resonator stays.
    SUB SPK_VelBurst(vbPh AS INTEGER, vbNx AS INTEGER)
        DIM vbV AS INTEGER, vbK AS INTEGER, vbBw AS SINGLE, vbA1 AS DOUBLE, vbA2 AS DOUBLE, vbG AS DOUBLE
        vbV = SPK_VelVowel%(vbNx)
        IF vbV < 0 THEN EXIT SUB
        vbBw = 0
        FOR vbK = 0 TO 11
            IF SPK_FmPhone%(SPK_FM_NOISEPH, vbK) = vbPh THEN vbBw = spkFm(SPK_FM_NBW + vbK)
        NEXT vbK
        SPK_ResoCoef SPK_VelF2!(spkF2(vbV)), vbBw, vbA1, vbA2, vbG
        spkRA1 = vbA1 : spkRA2 = vbA2 : spkRG = vbG
    END SUB

    ' Sibilant source (#466): the two-pole Butterworth high-pass of class shK (0 S, 1 SH) at shFc Hz.
    SUB SPK_SbHpCoef(shK AS INTEGER, shFc AS SINGLE)
        DIM shW AS DOUBLE, shC AS DOUBLE, shAl AS DOUBLE, shA0 AS DOUBLE
        shW = 6.283185307179586# * shFc / SAMPLE_RATE
        shC = COS(shW) : shAl = SIN(shW) / SQR(2#) : shA0 = 1# + shAl
        spkSbHB(shK) = (1# + shC) * 0.5# / shA0
        spkSbHA1(shK) = -2# * shC / shA0 : spkSbHA2(shK) = (1# - shAl) / shA0
    END SUB

    ' Sibilant source (#466) for sbPh, with sbNx the sound after it and sbPv the one before: the high-pass
    ' of its class, and its peak resonator (in spkRA1/spkRA2/spkRG), at the neighbour's F3 for the SH class.
    SUB SPK_SbSetup(sbPh AS INTEGER, sbNx AS INTEGER, sbPv AS INTEGER)
        DIM sbK AS INTEGER, sbFc AS SINGLE, sbBw AS SINGLE, sbA1 AS DOUBLE, sbA2 AS DOUBLE, sbG AS DOUBLE
        SELECT CASE sbPh
        CASE SPK_S, SPK_Z
            sbK = 0 : sbFc = SPK_SB_SFC : sbBw = SPK_SB_SBW
            spkSbPk = SPK_SB_SPK * SPK_SB_SLV : spkSbFl = SPK_SB_SFL * SPK_SB_SLV
        CASE SPK_SH, SPK_ZH, SPK_CH, SPK_JH
            sbK = 1 : sbFc = SPK_SB_SHFC : sbBw = SPK_SB_SHBW
            IF SPK_IsSon%(sbNx) THEN
                sbFc = spkF3(sbNx)
            ELSEIF SPK_IsSon%(sbPv) THEN
                sbFc = spkF3(sbPv)
            END IF
            IF sbFc < SPK_SB_SHLO THEN sbFc = SPK_SB_SHLO
            IF sbFc > SPK_SB_SHHI THEN sbFc = SPK_SB_SHHI
            spkSbPk = SPK_SB_SHPK * SPK_SB_SHLV : spkSbFl = SPK_SB_SHFL * SPK_SB_SHLV
        CASE ELSE
            spkSbOn = 0 : EXIT SUB
        END SELECT
        spkSbB = spkSbHB(sbK) : spkSbA1 = spkSbHA1(sbK) : spkSbA2 = spkSbHA2(sbK)
        spkSbX1 = 0 : spkSbX2 = 0 : spkSbY1 = 0 : spkSbY2 = 0
        SPK_ResoCoef sbFc, sbBw, sbA1, sbA2, sbG
        spkRA1 = sbA1 : spkRA2 = sbA2 : spkRG = sbG
        spkSbOn = -1
    END SUB

    ' One sample of the sibilant source (#466) from white noise sbX: high-passed, then the peak plus the flat part.
    FUNCTION SPK_SbNoise!(sbX AS SINGLE)
        DIM sbH AS SINGLE, sbR AS SINGLE
        sbH = spkSbB * (sbX - 2 * spkSbX1 + spkSbX2) - spkSbA1 * spkSbY1 - spkSbA2 * spkSbY2
        spkSbX2 = spkSbX1 : spkSbX1 = sbX : spkSbY2 = spkSbY1 : spkSbY1 = sbH
        sbR = spkRG * sbH + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = sbR
        SPK_SbNoise! = sbR * spkSbPk + sbH * spkSbFl
    END FUNCTION

    ' One sample of the prototype noise: white noise pnX through the three resonators, summed (power about pnX's).
    FUNCTION SPK_PrNoise!(pnX AS SINGLE)
        DIM pnK AS INTEGER, pnY AS SINGLE, pnS AS SINGLE
        FOR pnK = 0 TO 2
            pnY = spkPrG(pnK) * pnX + spkPrA1(pnK) * spkPrY1(pnK) - spkPrA2(pnK) * spkPrY2(pnK)
            spkPrY2(pnK) = spkPrY1(pnK) : spkPrY1(pnK) = pnY
            pnS = pnS + pnY * spkPrW(pnK)
        NEXT pnK
        SPK_PrNoise! = pnS
    END FUNCTION

    ' The SPK_NAMES token of a phoneme ID ("Y" for SPK_YW).
    FUNCTION SPK_PhName$(pnId AS INTEGER)
        DIM pnP AS INTEGER, pnQ AS INTEGER, pnK AS INTEGER
        pnP = 1
        FOR pnK = 1 TO pnId : pnP = INSTR(pnP, SPK_NAMES, " ") + 1 : NEXT pnK
        pnQ = INSTR(pnP, SPK_NAMES, " ") : IF pnQ = 0 THEN pnQ = LEN(SPK_NAMES) + 1
        SPK_PhName$ = MID$(SPK_NAMES, pnP, pnQ - pnP)
    END FUNCTION

    ' The phoneme ID in slot fpSlot (0-based) of a space-separated list of phoneme names.
    FUNCTION SPK_FmPhone%(fpList AS STRING, fpSlot AS INTEGER)
        DIM fpP AS INTEGER, fpQ AS INTEGER, fpK AS INTEGER, fpId AS INTEGER, fpSt AS INTEGER
        fpP = 1
        FOR fpK = 1 TO fpSlot : fpP = INSTR(fpP, fpList, " ") + 1 : NEXT fpK
        fpQ = INSTR(fpP, fpList, " ") : IF fpQ = 0 THEN fpQ = LEN(fpList) + 1
        SPK_ParsePhone MID$(fpList, fpP, fpQ - fpP), fpId, fpSt
        SPK_FmPhone% = fpId
    END FUNCTION

    SUB SPK_FmKeyDef(fkI AS INTEGER, fkKey AS STRING, fkLo AS DOUBLE, fkHi AS DOUBLE)
        spkFmKey(fkI) = fkKey : spkFmLo(fkI) = fkLo : spkFmHi(fkI) = fkHi
    END SUB

    ' The keys of speech_formants.ini and the range each value must be in.
    SUB SPK_FmDefine()
        DIM fdI AS INTEGER, fdN AS STRING
        FOR fdI = 0 TO SPK_FM_NV - 1
            fdN = SPK_PhName$(fdI)
            SPK_FmKeyDef SPK_FM_F1 + fdI, fdN + ".f1", 50, 6000
            SPK_FmKeyDef SPK_FM_F2 + fdI, fdN + ".f2", 50, 6000
            SPK_FmKeyDef SPK_FM_F3 + fdI, fdN + ".f3", 50, 6000
        NEXT fdI
        FOR fdI = 0 TO 11
            fdN = SPK_PhName$(SPK_FmPhone%(SPK_FM_NOISEPH, fdI))
            SPK_FmKeyDef SPK_FM_NFC + fdI, fdN + ".noise_fc", 100, 12000
            SPK_FmKeyDef SPK_FM_NBW + fdI, fdN + ".noise_bw", 20, 8000
            SPK_FmKeyDef SPK_FM_HP + fdI, SPK_PhName$(SPK_FmPhone%(SPK_FM_HPPH, fdI)) + ".hp", 0, 0.999
        NEXT fdI
        SPK_FmKeyDef SPK_FM_Q1, "table.q1", 1, 60
        SPK_FmKeyDef SPK_FM_Q2, "table.q2", 1, 60
        SPK_FmKeyDef SPK_FM_Q3, "table.q3", 1, 60
        SPK_FmKeyDef SPK_FM_F3W, "table.f3_weight", 0, 2
        SPK_FmKeyDef SPK_FM_F4, "table.f4", 1000, 8000
        SPK_FmKeyDef SPK_FM_F4Q, "table.f4_q", 1, 60
        SPK_FmKeyDef SPK_FM_F4L, "table.f4_level", 0, 2
        SPK_FmKeyDef SPK_FM_LN, "L.notch", 500, 5000
        SPK_FmKeyDef SPK_FM_LNQ, "L.notch_q", 1, 60
        SPK_FmKeyDef SPK_FM_LND, "L.notch_depth", 0, 2
        SPK_FmKeyDef SPK_FM_DUR + 0, "dur.vowel.unstressed", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 1, "dur.vowel.primary", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 2, "dur.vowel.secondary", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 3, "dur.sonorant", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 4, "dur.voiced_fricative", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 5, "dur.voiced_stop", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 6, "dur.voiceless_fricative", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 7, "dur.voiceless_stop", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 8, "dur.affricate", 200, 30000
        SPK_FmKeyDef SPK_FM_DUR + 9, "dur.silence", 200, 30000
        SPK_FmKeyDef SPK_FM_RELPTK, "release.voiceless_stop", 0.05, 0.95
        SPK_FmKeyDef SPK_FM_RELBDG, "release.voiced_stop", 0.05, 0.95
        SPK_FmKeyDef SPK_FM_RELAFF, "release.affricate", 0.05, 0.95
        SPK_FmKeyDef SPK_FM_FADE, "fade", 1, 2000
        SPK_FmKeyDef SPK_FM_GLIDE, "glide", 0, 10000
        SPK_FmKeyDef SPK_FM_BURST, "burst", 1, 5000
        SPK_FmKeyDef SPK_FM_BURSTV, "burst_voiced", 1, 5000
        SPK_FmKeyDef SPK_FM_GVOW, "gain.vowel", 0, 2
        SPK_FmKeyDef SPK_FM_GNAS, "gain.nasal", 0, 2
        SPK_FmKeyDef SPK_FM_GLIQ, "gain.liquid", 0, 2
        SPK_FmKeyDef SPK_FM_GVST, "gain.voiced_stop", 0, 2
        SPK_FmKeyDef SPK_FM_NASLP, "nasal_lowpass", 0.001, 1
        SPK_FmKeyDef SPK_FM_LVFB, "level.voiced_fric_buzz", 0, 4
        SPK_FmKeyDef SPK_FM_LVFN, "level.voiced_fric_noise", 0, 4
        SPK_FmKeyDef SPK_FM_LZN, "level.z_noise", 0, 4
        SPK_FmKeyDef SPK_FM_LFN, "level.fric_noise", 0, 4
        SPK_FmKeyDef SPK_FM_LSN, "level.s_noise", 0, 4
        SPK_FmKeyDef SPK_FM_LSHN, "level.sh_noise", 0, 4
        SPK_FmKeyDef SPK_FM_LVB, "level.voice_bar", 0, 4
        SPK_FmKeyDef SPK_FM_LVBU, "level.voiced_burst", 0, 4
        SPK_FmKeyDef SPK_FM_LBU, "level.burst", 0, 4
        SPK_FmKeyDef SPK_FM_LBUD, "level.burst_decay", 0, 1
        SPK_FmKeyDef SPK_FM_LASP, "level.aspiration", 0, 4
        SPK_FmKeyDef SPK_FM_LASPD, "level.aspiration_decay", 0, 4
        SPK_FmKeyDef SPK_FM_LAFN, "level.affricate_noise", 0, 4
        SPK_FmKeyDef SPK_FM_LJHV, "level.jh_voicing", 0, 4
        SPK_FmKeyDef SPK_FM_LAFO, "level.affricate_onset", 0, 8
        SPK_FmKeyDef SPK_FM_LOUT, "level.output", 0, 4
    END SUB

    ' A plain decimal number: optional minus, digits, optional point and digits.
    FUNCTION SPK_FmIsNum%(fnT AS STRING)
        DIM fnI AS INTEGER, fnC AS STRING, fnDig AS INTEGER, fnDot AS INTEGER
        SPK_FmIsNum% = 0
        FOR fnI = 1 TO LEN(fnT)
            fnC = MID$(fnT, fnI, 1)
            IF fnC >= "0" AND fnC <= "9" THEN
                fnDig = -1
            ELSEIF fnC = "." AND fnDot = 0 THEN
                fnDot = -1
            ELSEIF fnC = "-" AND fnI = 1 THEN
            ELSE
                EXIT FUNCTION
            END IF
        NEXT fnI
        SPK_FmIsNum% = fnDig
    END FUNCTION

    ' Read formants ini text: each key it holds over the shipped values (spkFmDef). frFull: the
    ' embedded file at SPK_Init, which must hold every key and becomes the shipped values (the tables
    ' are built after it). Otherwise the wavetables of the phonemes whose formants changed are rebuilt
    ' (all of them when a table.* or L.notch* value changed). 0 and spkFmErr on an unknown key, a
    ' missing key (frFull), or a value that is not a number or out of range; nothing changes then.
    FUNCTION SPK_FmRead%(frSrc AS STRING, frFull AS INTEGER)
        DIM frStore AS STRING, frP AS LONG, frQ AS LONG, frZ AS LONG, frKey AS STRING, frTxt AS STRING
        DIM frK AS INTEGER, frV AS DOUBLE, frI AS INTEGER, frAll AS INTEGER
        DIM frNew(0 TO SPK_FM_N - 1) AS DOUBLE, frSeen(0 TO SPK_FM_N - 1) AS INTEGER, frCh(0 TO 39) AS INTEGER
        SPK_FmRead% = 0 : spkFmErr = ""
        FOR frI = 0 TO SPK_FM_N - 1 : frNew(frI) = spkFmDef(frI) : NEXT frI
        frStore = CFG_Parse$(frSrc)
        frP = 1
        DO WHILE frP <= LEN(frStore)
            frQ = INSTR(frP, frStore, CHR$(1)) : IF frQ = 0 THEN EXIT DO
            frZ = INSTR(frQ + 1, frStore, CHR$(2)) : IF frZ = 0 THEN frZ = LEN(frStore) + 1
            frKey = MID$(frStore, frP, frQ - frP) : frTxt = MID$(frStore, frQ + 1, frZ - frQ - 1)
            frP = frZ + 1
            frK = -1
            FOR frI = 0 TO SPK_FM_N - 1
                IF spkFmKey(frI) = frKey THEN frK = frI : EXIT FOR
            NEXT frI
            IF frK < 0 THEN spkFmErr = "unknown key " + frKey : EXIT FUNCTION
            IF SPK_FmIsNum%(frTxt) = 0 THEN spkFmErr = frKey + ": not a number" : EXIT FUNCTION
            frV = VAL(frTxt)
            IF frV < spkFmLo(frK) OR frV > spkFmHi(frK) THEN
                spkFmErr = frKey + ":" + STR$(spkFmLo(frK)) + " to" + STR$(spkFmHi(frK)) : EXIT FUNCTION
            END IF
            frNew(frK) = frV : frSeen(frK) = -1
        LOOP
        IF frFull THEN
            FOR frI = 0 TO SPK_FM_N - 1
                IF frSeen(frI) = 0 THEN spkFmErr = "missing key " + spkFmKey(frI) : EXIT FUNCTION
            NEXT frI
            FOR frI = 0 TO SPK_FM_N - 1 : spkFmDef(frI) = frNew(frI) : NEXT frI
        END IF
        FOR frI = SPK_FM_Q1 TO SPK_FM_LND
            IF frNew(frI) <> spkFm(frI) THEN frAll = -1
        NEXT frI
        FOR frI = 0 TO SPK_FM_NV - 1
            IF frNew(SPK_FM_F1 + frI) <> spkFm(SPK_FM_F1 + frI) OR frNew(SPK_FM_F2 + frI) <> spkFm(SPK_FM_F2 + frI) OR frNew(SPK_FM_F3 + frI) <> spkFm(SPK_FM_F3 + frI) THEN frCh(frI) = -1
        NEXT frI
        FOR frI = 0 TO SPK_FM_N - 1 : spkFm(frI) = frNew(frI) : NEXT frI
        SPK_FmApply
        IF frFull = 0 THEN
            IF frAll THEN
                SPK_BuildAllWaves
            ELSE
                FOR frI = 0 TO 39
                    IF frCh(frI) THEN SPK_BuildPhoneWaves frI
                NEXT frI
            END IF
        END IF
        SPK_FmRead% = -1
    END FUNCTION

    ' Formants ini text over the shipped values (a key it leaves out keeps the shipped value), for
    ' tuning: only the wavetables that change are rebuilt. 0 and spkFmErr if it is refused.
    FUNCTION SPK_FormantsLoad%(flSrc AS STRING)
        SPK_FormantsLoad% = SPK_FmRead%(flSrc, 0)
    END FUNCTION

    ' The same, from a file. 0 and spkFmErr if it is missing or refused.
    FUNCTION SPK_FormantsLoadFile%(ffPath AS STRING)
        SPK_FormantsLoadFile% = 0
        IF _FILEEXISTS(ffPath) = 0 THEN spkFmErr = "no file " + ffPath : EXIT FUNCTION
        SPK_FormantsLoadFile% = SPK_FmRead%(_READFILE$(ffPath), 0)
    END FUNCTION

    ' Set the synthesis tables from spkFm (the wavetables themselves are built by the caller).
    SUB SPK_FmApply()
        DIM faI AS INTEGER, faJ AS INTEGER, faPh AS INTEGER, faRow AS INTEGER
        DIM faFc AS SINGLE, faBw AS SINGLE, faN AS LONG, faS AS SINGLE
        FOR faI = 0 TO SPK_FM_NV - 1
            spkF1(faI) = spkFm(SPK_FM_F1 + faI) : spkF2(faI) = spkFm(SPK_FM_F2 + faI) : spkF3(faI) = spkFm(SPK_FM_F3 + faI)
        NEXT faI
        FOR faI = 0 TO 39
            SELECT CASE faI
            CASE SPK_AA TO SPK_UW
                FOR faJ = 0 TO 2 : spkDur(faI, faJ) = spkFm(SPK_FM_DUR + faJ) : NEXT faJ
            CASE ELSE
                SELECT CASE faI
                CASE SPK_L TO SPK_YW : faRow = 3
                CASE SPK_DH TO SPK_ZH : faRow = 4
                CASE SPK_B TO SPK_G : faRow = 5
                CASE SPK_F TO SPK_HH : faRow = 6
                CASE SPK_P TO SPK_K : faRow = 7
                CASE SPK_CH, SPK_JH : faRow = 8
                CASE ELSE : faRow = 9
                END SELECT
                FOR faJ = 0 TO 2 : spkDur(faI, faJ) = spkFm(SPK_FM_DUR + faRow) : NEXT faJ
            END SELECT
        NEXT faI
        faN = spkFm(SPK_FM_FADE) : SPK_FADE = AUD_N&(faN)
        faN = spkFm(SPK_FM_GLIDE) : spkGLIDE = AUD_N&(faN)
        faN = spkFm(SPK_FM_BURST) : spkBURST = AUD_N&(faN)
        faN = spkFm(SPK_FM_BURSTV) : spkBURSTV = AUD_N&(faN)
        spkKmGap = AUD_N&(SPK_KM_GAP) : spkKmLen = AUD_N&(SPK_KM_LEN) : spkGvLen = AUD_N&(SPK_GV_LEN)
        faS = spkFm(SPK_FM_NASLP) : spkNasC = AUD_Smooth!(faS)   ' one-pole low-pass at ~600 Hz
        spkVfK = AUD_Smooth!(SPK_VF_LP)
        SPK_SbHpCoef 0, SPK_SB_SP : SPK_SbHpCoef 1, SPK_SB_SHP
        FOR faI = 0 TO 11
            faPh = SPK_FmPhone%(SPK_FM_NOISEPH, faI)
            faFc = spkFm(SPK_FM_NFC + faI) : faBw = spkFm(SPK_FM_NBW + faI)
            SPK_SetReso faPh, faFc, faBw
        NEXT faI
        ' the high-pass of the plain noise; CH JH and the voiced sounds never use theirs
        FOR faI = 0 TO 39 : spkHpK(faI) = 0.900# : NEXT faI
        spkHpK(SPK_CH) = 0.774# : spkHpK(SPK_JH) = 0.774#
        FOR faI = 0 TO 11 : spkHpK(SPK_FmPhone%(SPK_FM_HPPH, faI)) = spkFm(SPK_FM_HP + faI) : NEXT faI
    END SUB

    ' One IN prosody knob: its speech.ini key, default (also its value until the ini is read), range, nudge step.
    SUB SPK_PkDefine(pkI AS INTEGER, pkKey AS STRING, pkDef AS SINGLE, pkLo AS SINGLE, pkHi AS SINGLE, pkInc AS SINGLE)
        spkPkKey(pkI) = pkKey : spkPkDef(pkI) = pkDef : spkPk(pkI) = pkDef
        spkPkMin(pkI) = pkLo : spkPkMax(pkI) = pkHi : spkPkInc(pkI) = pkInc
    END SUB

    ' Set knob psI, clamped to its range, and re-plan the queued line's pitch.
    SUB SPK_PkSet(psI AS INTEGER, psV AS SINGLE)
        IF psV < spkPkMin(psI) THEN psV = spkPkMin(psI)
        IF psV > spkPkMax(psI) THEN psV = spkPkMax(psI)
        spkPk(psI) = CSng(INT(psV / spkPkInc(psI) + 0.5) * spkPkInc(psI))
        SPK_PlanPitch
    END SUB

    ' The table pitch step nearest a pitch (formants then shift by at most half a step).
    FUNCTION SPK_NearLv%(nlF AS SINGLE)
        DIM nlI AS INTEGER, nlBest AS INTEGER, nlR AS SINGLE, nlBestR AS SINGLE
        nlBestR = 1E9
        FOR nlI = 0 TO SPK_NLV - 1
            nlR = nlF / spkLvF0(nlI) : IF nlR < 1 THEN nlR = 1 / nlR
            IF nlR < nlBestR THEN nlBestR = nlR : nlBest = nlI
        NEXT nlI
        SPK_NearLv% = nlBest
    END FUNCTION

    ' How far a voice's formants move with its pitch: 1 while the stress pitches (110 to 155 Hz) shifted by
    ' vtSemi semitones stay inside the tables' range, else the factor by which they overshoot it. Applied to
    ' the whole line, so one speaker keeps one vocal tract size whatever the stress.
    FUNCTION SPK_VoiceTract!(vtSemi AS SINGLE)
        DIM vtR AS SINGLE
        vtR = 2 ^ (vtSemi / 12)
        SPK_VoiceTract! = 1
        IF spkLvF0(SPK_StressLv%(1)) * vtR > spkLvF0(SPK_NLV - 1) THEN SPK_VoiceTract! = spkLvF0(SPK_StressLv%(1)) * vtR / spkLvF0(SPK_NLV - 1)
        IF spkLvF0(SPK_StressLv%(0)) * vtR < spkLvF0(0) THEN SPK_VoiceTract! = spkLvF0(SPK_StressLv%(0)) * vtR / spkLvF0(0)
    END FUNCTION

    ' The index of voice viName (any case), or -1.
    FUNCTION SPK_VoiceIdx%(viName AS STRING)
        DIM viI AS INTEGER
        SPK_VoiceIdx% = -1
        FOR viI = 0 TO spkVoiceN - 1
            IF LCASE$(spkVoiceId(viI)) = LCASE$(viName) THEN SPK_VoiceIdx% = viI : EXIT FUNCTION
        NEXT viI
    END FUNCTION

    ' Speak the queued line in voice svName; "" or "default" is the default voice. Call it right after
    ' SPK_Say, as SPK_SetPreset is: every new line starts in the default voice.
    SUB SPK_SetVoice(svName AS STRING)
        DIM svI AS INTEGER
        spkVoiceShift = 0
        IF svName = "" OR LCASE$(svName) = "default" THEN EXIT SUB
        svI = SPK_VoiceIdx%(svName)
        IF svI < 0 THEN DBG_Print "SPEECH WARNING: no voice." + svName + " in speech.ini; using the default voice" : EXIT SUB
        spkVoiceShift = spkVoiceSemi(svI)
    END SUB

    ' The original pitch step for a stress level: 110 / 155 / 130 Hz.
    FUNCTION SPK_StressLv%(slSt AS INTEGER)
        SELECT CASE slSt
        CASE 1    : SPK_StressLv% = 9
        CASE 2    : SPK_StressLv% = 6
        CASE ELSE : SPK_StressLv% = 3
        END SELECT
    END FUNCTION

    ' Vowels and sonorants (L M N NG R W Y): the sounds GL joins without a level notch.
    FUNCTION SPK_IsSon%(isPh AS INTEGER)
        SPK_IsSon% = (isPh >= SPK_AA AND isPh <= SPK_YW)
    END FUNCTION

    ' The voiced table a vowel glides from or toward next to a consonant (-1 = none).
    FUNCTION SPK_Locus%(loPh AS INTEGER)
        SELECT CASE loPh
        CASE SPK_P, SPK_B : SPK_Locus% = SPK_B
        CASE SPK_T, SPK_D : SPK_Locus% = SPK_D
        CASE SPK_K, SPK_G : SPK_Locus% = SPK_G
        CASE SPK_F, SPK_V : SPK_Locus% = SPK_V
        CASE SPK_TH, SPK_DH : SPK_Locus% = SPK_DH
        CASE SPK_S, SPK_Z : SPK_Locus% = SPK_Z
        CASE SPK_SH, SPK_ZH, SPK_CH, SPK_JH : SPK_Locus% = SPK_ZH
        CASE SPK_AA TO SPK_YW : SPK_Locus% = loPh
        CASE ELSE : SPK_Locus% = -1
        END SELECT
    END FUNCTION

    ' Level of a phoneme's voiced buzz (vowels and sonorants; B/D/G at their release).
    FUNCTION SPK_Gain!(gnPh AS INTEGER)
        SELECT CASE gnPh
        CASE SPK_M, SPK_N, SPK_NG : IF spkFx(SPK_FX_NL) THEN SPK_Gain! = spkFm(SPK_FM_GNAS) ELSE SPK_Gain! = spkFm(SPK_FM_GVOW)
        CASE SPK_L, SPK_R, SPK_W, SPK_YW : IF spkFx(SPK_FX_NL) THEN SPK_Gain! = spkFm(SPK_FM_GLIQ) ELSE SPK_Gain! = spkFm(SPK_FM_GVOW)
        CASE SPK_B, SPK_D, SPK_G : SPK_Gain! = spkFm(SPK_FM_GVST)
        CASE ELSE : SPK_Gain! = spkFm(SPK_FM_GVOW)
        END SELECT
    END FUNCTION

    ' ============================================================
    ' Load next phoneme's wavetable from pre-built library (fast array copy).
    ' Saves outgoing wave to spkWavePrev for coarticulation blend, and plans
    ' this phoneme's edges and glides for SPK_AdvanceOne.
    ' ============================================================
    SUB SPK_BuildWave(phoneID AS INTEGER, stress AS INTEGER)
        DIM bwJ AS INTEGER, bwLv AS INTEGER, bwVar AS INTEGER, bwSrc AS INTEGER, bwNx AS INTEGER, bwLo AS INTEGER
        DIM bwDur AS LONG, bwGl AS LONG, bwGlMax AS LONG, bwGlPtk AS LONG, bwF0 AS SINGLE, bwGainWas AS SINGLE, bwPrevRel AS INTEGER

        bwPrevRel = spkPrRel : spkPrRel = 0 : spkPrOn = 0 : spkTrOn = 0 : spkVstOn = 0
        bwVar = 0 : IF spkFx(SPK_FX_HB) THEN bwVar = 1
        IF spkFx(SPK_FX_IN) AND spkPhoneIdx < spkPhoneCount THEN
            bwF0 = spkPF0(spkPhoneIdx) : bwLv = SPK_NearLv%(bwF0)
        ELSE
            bwLv = SPK_StressLv%(stress) : bwF0 = spkLvF0(bwLv)
        END IF
        IF spkVoiceShift <> 0 THEN
            bwF0 = bwF0 * 2 ^ (spkVoiceShift / 12) : bwLv = SPK_NearLv%(bwF0 / SPK_VoiceTract!(spkVoiceShift))
        END IF
        bwGainWas = spkGainB : spkStepPrev = spkWaveStep
        IF spkPhoneIdx + 1 < spkPhoneCount THEN bwNx = spkPhones(spkPhoneIdx + 1) ELSE bwNx = SPK_SIL
        bwDur = SPK_PhoneDur&(phoneID, stress)
        bwGlMax = spkGLIDE : IF spkProto(SPK_PR_TR) AND spkFx(SPK_FX_GL) THEN bwGlMax = CLNG(spkGLIDE * SPK_TR_GLIDE)
        bwGl = bwGlMax : IF bwGl > bwDur \ 2 THEN bwGl = bwDur \ 2
        bwGlPtk = spkGLIDE : IF bwGlPtk > bwDur \ 2 THEN bwGlPtk = bwDur \ 2   ' #452: next to P T K the glide keeps its length (their place cue), except into a vowel after P T (#461)

        spkFadeIn = -1 : spkFadeOut = -1 : spkGlIn = 0 : spkGlOut = 0
        spkGainB = SPK_Gain!(phoneID)
        IF spkFx(SPK_FX_IN) AND phoneID <= SPK_UW AND stress = 0 THEN spkGainB = spkGainB * 10 ^ (-spkPk(SPK_PK_LOUD) / 20)
        spkGainA = spkGainB
        bwSrc = 0
        IF spkFx(SPK_FX_GL) AND SPK_IsSon%(phoneID) THEN
            ' glide in from what the previous sound ended on, or from a consonant's locus table
            IF SPK_IsSon%(spkPrevPhoneID) THEN
                IF spkDiEnd(spkPrevPhoneID) >= 0 THEN
                    FOR bwJ = 0 TO SPK_WAVE_LEN - 1 : spkWavePrev(bwJ) = spkWaveB(bwJ) : NEXT bwJ
                ELSE
                    FOR bwJ = 0 TO SPK_WAVE_LEN - 1 : spkWavePrev(bwJ) = spkWave(bwJ) : NEXT bwJ
                END IF
                bwSrc = -1
            ELSE
                bwLo = SPK_Locus%(spkPrevPhoneID)
                IF bwLo >= 0 AND bwPrevRel = 0 THEN
                    FOR bwJ = 0 TO SPK_WAVE_LEN - 1 : spkWavePrev(bwJ) = spkWaveLib(bwVar, bwLo, bwLv, bwJ) : NEXT bwJ
                    bwSrc = -1
                END IF
            END IF
            IF bwSrc THEN
                spkGlIn = bwGl
                IF spkPrevPhoneID = SPK_K THEN spkGlIn = bwGlPtk   ' #461: after P and T the glide in is halved too, after K it is not
                IF spkFx(SPK_FX_NL) AND (spkPrevPhoneID = SPK_L OR spkPrevPhoneID = SPK_R OR spkPrevPhoneID = SPK_W OR spkPrevPhoneID = SPK_YW) THEN
                    spkGlIn = CLNG(spkPk(SPK_PK_LIQ) * bwGlMax) : IF spkGlIn > bwDur \ 2 THEN spkGlIn = bwDur \ 2
                END IF
            END IF
            IF SPK_IsSon%(spkPrevPhoneID) OR spkPrevPhoneID = SPK_B OR spkPrevPhoneID = SPK_D OR spkPrevPhoneID = SPK_G THEN
                spkFadeIn = 0 : spkGainA = bwGainWas   ' the level the previous sound ended on
            END IF
            IF bwPrevRel THEN spkGainA = spkGainB      ' prototype B D G release: already at this sound's table and level
            IF SPK_IsSon%(bwNx) THEN
                spkFadeOut = 0
                IF SPK_NgoOn%(phoneID, bwNx) THEN spkGlOut = bwGl   ' #475: toward the nasal's place
            ELSE
                bwLo = SPK_Locus%(bwNx)
                IF bwLo >= 0 THEN
                    FOR bwJ = 0 TO SPK_WAVE_LEN - 1 : spkWaveNext(bwJ) = spkWaveLib(bwVar, bwLo, bwLv, bwJ) : NEXT bwJ
                    spkGlOut = bwGl
                    IF bwNx = SPK_P OR bwNx = SPK_T OR bwNx = SPK_K THEN spkGlOut = bwGlPtk
                END IF
            END IF
        ELSE
            FOR bwJ = 0 TO SPK_WAVE_LEN - 1
                spkWavePrev(bwJ) = spkWave(bwJ)
            NEXT bwJ
            IF spkFx(SPK_FX_GL) AND (phoneID = SPK_B OR phoneID = SPK_D OR phoneID = SPK_G) AND SPK_IsSon%(bwNx) THEN spkFadeOut = 0
        END IF

        IF spkFx(SPK_FX_IN) OR spkVoiceShift <> 0 THEN
            spkWaveStep = SPK_WAVE_LEN * bwF0 / audTune
        ELSE
            SELECT CASE stress
            CASE 1    : spkWaveStep = SPK_WAVE_LEN * 155.0 / audTune
            CASE 2    : spkWaveStep = SPK_WAVE_LEN * 130.0 / audTune
            CASE ELSE : spkWaveStep = SPK_WAVE_LEN * 110.0 / audTune
            END SELECT
        END IF

        spkStepCur = spkWaveStep
        FOR bwJ = 0 TO SPK_WAVE_LEN - 1
            spkWave(bwJ) = spkWaveLib(bwVar, phoneID, bwLv, bwJ)
        NEXT bwJ
        IF spkDiEnd(phoneID) >= 0 THEN
            FOR bwJ = 0 TO SPK_WAVE_LEN - 1
                spkWaveB(bwJ) = spkWaveLib(bwVar, spkDiEnd(phoneID), bwLv, bwJ)
            NEXT bwJ
        END IF
        spkCurLv = bwLv : spkCurVar = bwVar

        spkHpCoeff = AUD_Decay#(spkHpK(phoneID))
        spkHpX1 = 0.0 : spkHpY1 = 0.0
        spkRA1 = spkRsA1(phoneID) : spkRA2 = spkRsA2(phoneID) : spkRG = spkRsG(phoneID) : spkRY1 = 0 : spkRY2 = 0
        IF spkProto(SPK_PR_VEL) AND phoneID = SPK_G THEN SPK_VelBurst phoneID, bwNx
        spkSbOn = 0
        IF spkProto(SPK_PR_SB) AND spkFx(SPK_FX_FR) THEN SPK_SbSetup phoneID, bwNx, spkPrevPhoneID
        SELECT CASE phoneID
        CASE SPK_P, SPK_T, SPK_K : spkRelAt = CLNG(bwDur * spkFm(SPK_FM_RELPTK))
        CASE SPK_B, SPK_D, SPK_G : spkRelAt = CLNG(bwDur * spkFm(SPK_FM_RELBDG))
            IF spkProto(SPK_PR_VST) AND spkFx(SPK_FX_BU) AND SPK_IsSon%(bwNx) = 0 THEN spkVstOn = -1 : spkRelAt = CLNG(bwDur * SPK_VST_REL)
        CASE SPK_CH, SPK_JH : spkRelAt = CLNG(bwDur * spkFm(SPK_FM_RELAFF))
            IF spkProto(SPK_PR_AF) AND spkFx(SPK_FX_FR) THEN spkRelAt = CLNG(bwDur * SPK_AF_REL)
        CASE ELSE : spkRelAt = 0
        END SELECT
        spkNasal = spkFx(SPK_FX_NL) AND (phoneID = SPK_M OR phoneID = SPK_N OR phoneID = SPK_NG)
        spkLpInit = -1
        spkNasK = spkNasC
        SELECT CASE phoneID
        CASE SPK_HH
            IF spkProto(SPK_PR_HH) THEN SPK_PrVowelNoise bwNx
        CASE SPK_P, SPK_T, SPK_K
            IF spkProto(SPK_PR_ASP) AND spkFx(SPK_FX_BU) THEN SPK_PrVowelNoise bwNx
        CASE SPK_B, SPK_D, SPK_G
            IF spkProto(SPK_PR_BDG) AND spkFx(SPK_FX_BU) AND SPK_IsSon%(bwNx) THEN
                FOR bwJ = 0 TO SPK_WAVE_LEN - 1 : spkWaveNext(bwJ) = spkWaveLib(bwVar, bwNx, bwLv, bwJ) : NEXT bwJ
                spkGainNx = SPK_Gain!(bwNx) : spkPrRel = -1
            END IF
        CASE SPK_N, SPK_NG
            IF spkProto(SPK_PR_NAS) THEN spkNasK = 1 - (1 - spkNasC) ^ 4
        END SELECT
        spkKLv = 1 : spkKmOn = 0 : spkAspPl = 0 : spkGLv = 1 : spkGVot = 0
        IF phoneID = SPK_K AND spkFx(SPK_FX_BU) THEN SPK_KSetup
        IF phoneID = SPK_T AND spkProto(SPK_PR_TASP) AND spkPrOn THEN SPK_TAspSetup
        IF phoneID = SPK_G AND spkFx(SPK_FX_BU) THEN SPK_GSetup bwNx
        IF spkProto(SPK_PR_TR) AND spkFx(SPK_FX_GL) THEN SPK_TrSetup phoneID, bwNx, bwDur, bwVar, bwLv
    END SUB

    ' ============================================================
    ' Parse a phoneme token like "EH1" or "SH" into ID and stress.
    ' ============================================================
    SUB SPK_ParsePhone(tok AS STRING, phID AS INTEGER, stress AS INTEGER)
        DIM bare AS STRING, lastC AS STRING, p AS INTEGER, scan AS STRING
        DIM rest AS STRING

        bare = tok
        stress = 0
        IF LEN(bare) > 0 THEN
            lastC = RIGHT$(bare, 1)
            IF lastC >= "0" AND lastC <= "9" THEN
                stress = VAL(lastC)
                bare = LEFT$(bare, LEN(bare) - 1)
            END IF
        END IF

        ' Linear scan of SPK_NAMES
        rest = SPK_NAMES
        DIM cur AS INTEGER : cur = 0
        DO WHILE LEN(rest) > 0
            p = INSTR(rest, " ")
            IF p > 0 THEN
                scan = LEFT$(rest, p - 1)
                rest = MID$(rest, p + 1)
            ELSE
                scan = rest : rest = ""
            END IF
            IF scan = bare THEN
                phID = cur
                EXIT SUB
            END IF
            cur = cur + 1
        LOOP
        phID = SPK_SIL   ' unknown -> silence
    END SUB

    ' ============================================================
    ' Append phoneme tokens from a space-separated string into the
    ' utterance queue.  phStr is like "EH1 L OW0".
    ' ============================================================
    SUB SPK_AppendPhoneStr(phStr AS STRING)
        DIM rest AS STRING : rest = phStr
        DIM tok AS STRING, p AS INTEGER
        DIM phID AS INTEGER, stress AS INTEGER

        DO WHILE LEN(rest) > 0
            rest = LTRIM$(rest)
            p = INSTR(rest, " ")
            IF p > 0 THEN
                tok = LEFT$(rest, p - 1)
                rest = MID$(rest, p + 1)
            ELSE
                tok = rest : rest = ""
            END IF
            IF LEN(tok) > 0 THEN
                SPK_ParsePhone tok, phID, stress
                IF spkPhoneCount < SPK_PHONE_MAX THEN
                    spkPhones(spkPhoneCount) = phID
                    spkStress(spkPhoneCount) = stress
                    spkPhoneCount = spkPhoneCount + 1
                END IF
            END IF
        LOOP
    END SUB

    ' ============================================================
    ' Spell an unknown word letter-by-letter using letter-name phonemes.
    ' ============================================================
    SUB SPK_SpellWord(wrd AS STRING)
        DIM i AS INTEGER, c AS INTEGER
        FOR i = 1 TO LEN(wrd)
            c = ASC(MID$(wrd, i, 1)) - ASC("A")
            IF c >= 0 AND c <= 25 THEN
                SPK_AppendPhoneStr spkLetterSeq(c)
                ' short pause between letters
                IF spkPhoneCount < SPK_PHONE_MAX THEN
                    spkPhones(spkPhoneCount) = SPK_SIL
                    spkStress(spkPhoneCount) = 0
                    spkPhoneCount = spkPhoneCount + 1
                END IF
            END IF
        NEXT i
    END SUB

    ' ============================================================
    ' Binary search in sorted spkDictWord array.
    ' Sets result to found index, or -1 if not found.
    ' ============================================================
    SUB SPK_DictFind(wrd AS STRING, result AS INTEGER)
        DIM lo AS INTEGER, hi AS INTEGER, mdx AS INTEGER
        lo = 0 : hi = spkDictCount - 1
        result = -1
        DO WHILE lo <= hi
            mdx = (lo + hi) \ 2
            IF spkDictWord(mdx) = wrd THEN
                result = mdx
                EXIT SUB
            ELSEIF spkDictWord(mdx) < wrd THEN
                lo = mdx + 1
            ELSE
                hi = mdx - 1
            END IF
        LOOP
    END SUB

    ' ============================================================
    ' Reconstruct CMU phoneme string for a loaded dict entry.
    ' e.g. SPK_PhoneStr$(idx) -> "S IH1 R IY0 AH0 S L IY0"
    ' Vowels (ID 0-14) get stress digit appended; consonants do not.
    ' ============================================================
    FUNCTION SPK_PhoneStr$(pfsIdx AS INTEGER)
        DIM pfsOut AS STRING, pfsI AS INTEGER, pfsN AS INTEGER, pfsPh AS INTEGER
        DIM pfsP AS INTEGER, pfsQ AS INTEGER, pfsToken AS STRING
        pfsOut = ""
        FOR pfsI = 0 TO spkDictPhoneLen(pfsIdx) - 1
            pfsPh = spkDictPh(pfsIdx, pfsI)
            pfsN = 0 : pfsP = 1 : pfsToken = "?"
            DO WHILE pfsP <= LEN(SPK_NAMES)
                pfsQ = INSTR(pfsP, SPK_NAMES, " ")
                IF pfsQ = 0 THEN pfsQ = LEN(SPK_NAMES) + 1
                IF pfsN = pfsPh THEN
                    pfsToken = MID$(SPK_NAMES, pfsP, pfsQ - pfsP) : EXIT DO
                END IF
                pfsN = pfsN + 1 : pfsP = pfsQ + 1
            LOOP
            IF pfsPh <= 14 THEN pfsToken = pfsToken + LTRIM$(STR$(spkDictSt(pfsIdx, pfsI)))
            IF pfsI > 0 THEN pfsOut = pfsOut + " "
            pfsOut = pfsOut + pfsToken
        NEXT pfsI
        SPK_PhoneStr$ = pfsOut
    END FUNCTION

    ' Returns -1 if speech is still playing (in game time, SPK_Tick), 0 if done.
    FUNCTION SPK_IsPlaying%()
        SPK_IsPlaying% = (spkClkIdx < spkPhoneCount)
    END FUNCTION

    ' The phoneme being spoken in game time (the clock SPK_IsPlaying% reads), SPK_SIL when nothing is.
    ' Drives the narrator's mouth (src/2d/narratorlogic.bas); never read from the synth position.
    FUNCTION SPK_CurPhone%()
        IF spkClkIdx < spkPhoneCount THEN SPK_CurPhone% = spkPhones(spkClkIdx) ELSE SPK_CurPhone% = SPK_SIL
    END FUNCTION

    ' Synth samples of the current utterance the listener has heard, given sphBufferedN output
    ' samples still queued in the device (0 if the voice has not reached the speakers yet).
    FUNCTION SPK_HeardSynth&(sphBufferedN AS LONG)
        DIM sphOut AS LONG, sphV AS LONG
        IF sphBufferedN > SPK_RING - 1 THEN sphBufferedN = SPK_RING - 1
        IF sphBufferedN < 0 THEN sphBufferedN = 0
        sphOut = spkOutTotal - sphBufferedN
        IF sphOut < 1 THEN SPK_HeardSynth& = 0 : EXIT FUNCTION
        sphV = spkSynthAt(sphOut AND (SPK_RING - 1)) - spkSayBase
        IF sphV < 0 THEN sphV = 0
        SPK_HeardSynth& = sphV
    END FUNCTION

    ' One game frame of speech: AUD_FrameSamples& (735 at the reference rate) output samples (spkTimeScale synth samples
    ' each), however much audio the fill synthesised this frame.
    SUB SPK_Tick()
        DIM sptLeft AS LONG, sptD AS LONG, sptHeard AS LONG
        sptLeft = AUD_FrameSamples& * spkTimeScale
        IF spkAudioLock THEN
            sptHeard = SPK_HeardSynth&(spkBuffered)
            IF sptHeard - spkClkTotal > sptLeft THEN sptLeft = sptHeard - spkClkTotal
        END IF
        DO WHILE sptLeft > 0 AND spkClkIdx < spkPhoneCount
            sptD = SPK_PhoneDur&(spkPhones(spkClkIdx), spkStress(spkClkIdx)) - spkClkPos
            IF sptD < 1 THEN sptD = 1
            IF sptLeft < sptD THEN spkClkPos = spkClkPos + sptLeft : spkClkTotal = spkClkTotal + sptLeft : EXIT DO
            spkClkTotal = spkClkTotal + sptD
            sptLeft = sptLeft - sptD : spkClkPos = 0 : spkClkIdx = spkClkIdx + 1
        LOOP
    END SUB

    ' Speed factor k: 1.0 = natural spkDur table, >1 faster. Pauses scale ~k^1.6,
    ' vowels ~k^1.15, consonants ~k^0.35.
    SUB SPK_SetSpeed(sssK AS SINGLE)
        IF sssK <= 0 THEN sssK = 1.0
        spkScaleSil  = 1.0 / (sssK ^ 1.6)
        spkScaleVow  = 1.0 / (sssK ^ 1.15)
        spkScaleCons = 1.0 / (sssK ^ 0.35)
    END SUB

    ' Applies a narration preset: 1 SLOW, 2 NORMAL, 3 FAST (anything else = NORMAL).
    SUB SPK_SetPreset(sspLevel AS INTEGER)
        SELECT CASE sspLevel
            CASE 1 : SPK_SetSpeed SPK_SPEED_SLOW
            CASE 3 : SPK_SetSpeed SPK_SPEED_FAST
            CASE ELSE : SPK_SetSpeed SPK_SPEED_NORMAL
        END SELECT
    END SUB

    ' #479: vowel vsPh's stressed length factor from its intrinsic duration vsMs.
    SUB SPK_VdSet(vsPh AS INTEGER, vsMs AS SINGLE)
        spkVdK(vsPh) = (vsMs / SPK_VD_REF) ^ SPK_VD_POW
    END SUB

    ' #479: how far diphthong dtPh is along its glide at fraction dtT of itself (a held onset with proto_diphthong_onset).
    FUNCTION SPK_DiT!(dtPh AS INTEGER, dtT AS SINGLE)
        DIM dtH AS SINGLE
        SPK_DiT! = dtT
        IF spkProto(SPK_PR_DIH) = 0 THEN EXIT FUNCTION
        dtH = spkDiHold(dtPh)
        IF dtH <= 0 THEN EXIT FUNCTION
        IF dtT <= dtH THEN SPK_DiT! = 0 ELSE SPK_DiT! = (dtT - dtH) / (1 - dtH)
    END FUNCTION

    ' Scaled duration in samples of one phoneme at the current speed.
    FUNCTION SPK_PhoneDur&(spdPh AS INTEGER, spdSt AS INTEGER)
        DIM spdD AS LONG
        SELECT CASE spdPh
            CASE SPK_SIL : spdD = AUD_N&(INT(spkDur(spdPh, spdSt) * spkScaleSil))
            CASE SPK_AA TO SPK_UW
                IF spkProto(SPK_PR_VD) AND spdSt > 0 THEN
                    spdD = AUD_N&(INT(spkDur(spdPh, spdSt) * spkVdK(spdPh) * spkScaleVow))
                ELSE
                    spdD = AUD_N&(INT(spkDur(spdPh, spdSt) * spkScaleVow))
                END IF
            CASE ELSE : spdD = AUD_N&(INT(spkDur(spdPh, spdSt) * spkScaleCons))
        END SELECT
        IF spdD < 2 THEN spdD = 2
        SPK_PhoneDur& = spdD
    END FUNCTION

    ' Total samples the queued utterance takes at the current speed (no synthesis).
    FUNCTION SPK_QueueSamples&()
        DIM sqsI AS INTEGER, sqsT AS LONG
        FOR sqsI = 0 TO spkPhoneCount - 1
            sqsT = sqsT + SPK_PhoneDur&(spkPhones(sqsI), spkStress(sqsI))
        NEXT sqsI
        SPK_QueueSamples& = sqsT
    END FUNCTION

    ' Samples stTxt would take at narration preset stLevel, without disturbing the
    ' utterance currently queued/playing (its queue and speed are saved and restored).
    FUNCTION SPK_TextSamples&(stTxt AS STRING, stLevel AS INTEGER)
        DIM stsPh(0 TO SPK_PHONE_MAX - 1) AS INTEGER, stsSt(0 TO SPK_PHONE_MAX - 1) AS INTEGER, stsLv(0 TO SPK_PHONE_MAX - 1) AS SINGLE, stsBk(0 TO SPK_PHONE_MAX - 1) AS INTEGER
        DIM stsWS(0 TO SPK_MAX_WORDS - 1) AS INTEGER, stsWE(0 TO SPK_MAX_WORDS - 1) AS INTEGER
        DIM stsWT(0 TO SPK_MAX_WORDS - 1) AS STRING, stsWO(0 TO SPK_MAX_WORDS - 1) AS INTEGER
        DIM stsN AS INTEGER, stsIdx AS INTEGER, stsPos AS LONG, stsWN AS INTEGER, stsI AS INTEGER
        DIM stsPhase AS SINGLE, stsPrev AS INTEGER, stsSil AS SINGLE, stsVow AS SINGLE, stsCons AS SINGLE
        DIM stsClkIdx AS INTEGER, stsClkPos AS LONG, stsClkTotal AS LONG, stsBase AS LONG, stsVoice AS SINGLE

        stsN = spkPhoneCount : stsIdx = spkPhoneIdx : stsPos = spkSamplePos : stsWN = spkWordCount
        stsClkIdx = spkClkIdx : stsClkPos = spkClkPos : stsClkTotal = spkClkTotal : stsBase = spkSayBase
        stsPhase = spkWavePhase : stsPrev = spkPrevPhoneID : stsVoice = spkVoiceShift
        stsSil = spkScaleSil : stsVow = spkScaleVow : stsCons = spkScaleCons
        FOR stsI = 0 TO stsN - 1 : stsPh(stsI) = spkPhones(stsI) : stsSt(stsI) = spkStress(stsI) : stsLv(stsI) = spkPF0(stsI) : stsBk(stsI) = spkBrk(stsI) : NEXT stsI
        FOR stsI = 0 TO stsWN - 1
            stsWS(stsI) = spkWordStart(stsI) : stsWE(stsI) = spkWordEnd(stsI)
            stsWT(stsI) = spkWordText$(stsI) : stsWO(stsI) = spkWordOcc(stsI)
        NEXT stsI

        SPK_Say stTxt
        SPK_SetPreset stLevel
        SPK_TextSamples& = SPK_QueueSamples&

        spkPhoneCount = stsN : spkPhoneIdx = stsIdx : spkSamplePos = stsPos : spkWordCount = stsWN
        spkClkIdx = stsClkIdx : spkClkPos = stsClkPos : spkClkTotal = stsClkTotal : spkSayBase = stsBase
        spkWavePhase = stsPhase : spkPrevPhoneID = stsPrev : spkVoiceShift = stsVoice
        spkScaleSil = stsSil : spkScaleVow = stsVow : spkScaleCons = stsCons
        FOR stsI = 0 TO stsN - 1 : spkPhones(stsI) = stsPh(stsI) : spkStress(stsI) = stsSt(stsI) : spkPF0(stsI) = stsLv(stsI) : spkBrk(stsI) = stsBk(stsI) : NEXT stsI
        FOR stsI = 0 TO stsWN - 1
            spkWordStart(stsI) = stsWS(stsI) : spkWordEnd(stsI) = stsWE(stsI)
            spkWordText$(stsI) = stsWT(stsI) : spkWordOcc(stsI) = stsWO(stsI)
        NEXT stsI
    END FUNCTION

    ' Returns the word currently being spoken (for HUD indicator), or "" between words.
    FUNCTION SPK_CurWord$()
        DIM cwI AS INTEGER
        FOR cwI = 0 TO spkWordCount - 1
            IF spkClkIdx >= spkWordStart(cwI) AND spkClkIdx <= spkWordEnd(cwI) THEN
                SPK_CurWord$ = spkWordText$(cwI) : EXIT FUNCTION
            END IF
        NEXT cwI
        SPK_CurWord$ = ""
    END FUNCTION

    ' Returns the 0-based occurrence index of the current word within this utterance.
    ' Used to highlight exactly the right instance when the same word appears multiple times.
    FUNCTION SPK_CurWordOcc%()
        DIM cwI AS INTEGER
        FOR cwI = 0 TO spkWordCount - 1
            IF spkClkIdx >= spkWordStart(cwI) AND spkClkIdx <= spkWordEnd(cwI) THEN
                SPK_CurWordOcc% = spkWordOcc(cwI) : EXIT FUNCTION
            END IF
        NEXT cwI
        SPK_CurWordOcc% = 0
    END FUNCTION

    FUNCTION SPK_IsLetter%(ilC AS STRING)
        SPK_IsLetter% = (LEN(ilC) = 1 AND ((ilC >= "A" AND ilC <= "Z") OR (ilC >= "a" AND ilC <= "z")))
    END FUNCTION

    SUB SPK_Push(puPh AS INTEGER, puSt AS INTEGER)
        IF spkPhoneCount < SPK_PHONE_MAX THEN
            spkPhones(spkPhoneCount) = puPh : spkStress(spkPhoneCount) = puSt : spkPhoneCount = spkPhoneCount + 1
        END IF
    END SUB

    ' The plural / possessive -S, by the stem's last phoneme: IH0 Z after a sibilant,
    ' S after another voiceless consonant, Z otherwise.
    SUB SPK_AppendSuffix(sfLast AS INTEGER)
        SELECT CASE sfLast
        CASE SPK_S, SPK_Z, SPK_SH, SPK_ZH, SPK_CH, SPK_JH
            SPK_Push SPK_IH, 0 : SPK_Push SPK_Z, 0
        CASE SPK_P, SPK_T, SPK_K, SPK_F, SPK_TH, SPK_HH
            SPK_Push SPK_S, 0
        CASE ELSE
            SPK_Push SPK_Z, 0
        END SELECT
    END SUB

    ' IN: a pitch for every queued phoneme, in steps of the step_semitones knob from SPK_IN_REF.
    ' Pitch is set per word and flat inside it (unless stress_pitch_spread is above 0), so it only
    ' ever changes at a word boundary, as an instant step. A sentence starts SPK_IN_START up and
    ' declines declination_per_word a word, down to SPK_IN_FLOOR. The first accents_per_phrase words
    ' of each clause with a primary stress are raised accent_semitones. A clause's last word falls
    ' final_fall_semitones before . ! or the end of the text, and lifts rise_semitones before , ; :
    ' (1.5 times that before ?). Stress itself is carried by duration and, with IN, loudness.
    SUB SPK_PlanPitch()
        DIM ppA AS INTEGER, ppB AS INTEGER, ppI AS INTEGER, ppJ AS INTEGER, ppTyp AS INTEGER
        DIM ppW0 AS INTEGER, ppW1 AS INTEGER, ppLast0 AS INTEGER, ppNAcc AS INTEGER, ppPrim AS INTEGER
        DIM ppBase AS SINGLE, ppOff AS SINGLE, ppQ AS SINGLE, ppV AS SINGLE
        ppQ = spkPk(SPK_PK_STEP) : IF ppQ < 0.01 THEN ppQ = 0.01
        ppA = 0 : ppBase = SPK_IN_START
        DO WHILE ppA < spkPhoneCount
            ppB = ppA
            DO WHILE ppB < spkPhoneCount
                IF spkBrk(ppB) > 0 THEN EXIT DO
                ppB = ppB + 1
            LOOP
            IF ppB < spkPhoneCount THEN ppTyp = spkBrk(ppB) ELSE ppTyp = 2
            ' the clause's last word starts at ppLast0
            ppLast0 = -1 : ppI = ppA
            DO WHILE ppI < ppB
                IF spkPhones(ppI) <> SPK_SIL THEN
                    ppLast0 = ppI
                    DO WHILE ppI < ppB
                        IF spkPhones(ppI) = SPK_SIL THEN EXIT DO
                        ppI = ppI + 1
                    LOOP
                ELSE
                    ppI = ppI + 1
                END IF
            LOOP
            ppNAcc = 0 : ppI = ppA
            DO WHILE ppI < ppB
                IF spkPhones(ppI) = SPK_SIL THEN
                    spkPF0(ppI) = SPK_IN_REF * 2 ^ (ppBase / 12) : ppI = ppI + 1
                ELSE
                    ppW0 = ppI : ppW1 = ppI : ppPrim = 0
                    DO WHILE ppW1 < ppB
                        IF spkPhones(ppW1) = SPK_SIL THEN EXIT DO
                        IF spkPhones(ppW1) <= SPK_UW AND spkStress(ppW1) = 1 THEN ppPrim = -1
                        ppW1 = ppW1 + 1
                    LOOP
                    ppOff = ppBase
                    IF ppPrim AND ppNAcc < spkPk(SPK_PK_NACC) THEN ppOff = ppOff + spkPk(SPK_PK_ACC) : ppNAcc = ppNAcc + 1
                    IF ppW0 = ppLast0 THEN
                        SELECT CASE ppTyp
                        CASE 1 : ppOff = ppBase + spkPk(SPK_PK_RISE)
                        CASE 3 : ppOff = ppBase + 1.5 * spkPk(SPK_PK_RISE)
                        CASE ELSE : ppOff = ppBase - spkPk(SPK_PK_FALL)
                        END SELECT
                    END IF
                    FOR ppJ = ppW0 TO ppW1 - 1
                        ppV = ppOff
                        IF spkPhones(ppJ) <= SPK_UW THEN
                            IF spkStress(ppJ) = 1 THEN ppV = ppV + spkPk(SPK_PK_SPREAD) * 5.94
                            IF spkStress(ppJ) = 2 THEN ppV = ppV + spkPk(SPK_PK_SPREAD) * 2.88
                        END IF
                        ppV = INT(ppV / ppQ + 0.5) * ppQ
                        IF ppV < SPK_IN_LO THEN ppV = SPK_IN_LO
                        IF ppV > SPK_IN_HI THEN ppV = SPK_IN_HI
                        spkPF0(ppJ) = SPK_IN_REF * 2 ^ (ppV / 12)
                    NEXT ppJ
                    ppBase = ppBase - spkPk(SPK_PK_DECL) : IF ppBase < SPK_IN_FLOOR THEN ppBase = SPK_IN_FLOOR
                    ppI = ppW1
                END IF
            LOOP
            IF ppTyp >= 2 THEN ppBase = SPK_IN_START
            IF ppB < spkPhoneCount THEN spkPF0(ppB) = SPK_IN_REF * 2 ^ (ppBase / 12)
            ppA = ppB + 1
        LOOP
    END SUB

    ' ============================================================
    ' Queue text for speech.  Call at any time; SPK_Fill drains it.
    ' Do NOT call with a string literal — all spoken strings must
    ' live in gametext.txt so bake_speech_dict picks them up automatically.
    ' ============================================================
    ' Empty the queue for a new utterance, at natural speed in the default voice (the crawl applies the narration preset after).
    SUB SPK_SayReset()
        DIM srI AS INTEGER
        SPK_SetSpeed 1.0 : spkVoiceShift = 0
        spkPhoneCount = 0 : spkPhoneIdx = 0 : spkSamplePos = 0 : spkClkIdx = 0 : spkClkPos = 0 : spkClkTotal = 0 : spkSayBase = spkSynthTotal
        spkWavePhase = 0.0 : spkPrevPhoneID = SPK_SIL
        FOR srI = 0 TO SPK_PHONE_MAX - 1 : spkBrk(srI) = 0 : NEXT srI
        spkWordCount = 0
    END SUB

    ' A clause break (ppBrk 1: , ; :, two extra pauses, ~100 ms) or a sentence break (2: . ! and a
    ' paragraph, 3: ?, six extra pauses, ~300 ms), as SPK_PlanPitch reads them.
    SUB SPK_PushPause(ppBrk AS INTEGER)
        DIM ppK AS INTEGER, ppN AS INTEGER
        IF spkPhoneCount < SPK_PHONE_MAX THEN spkBrk(spkPhoneCount) = ppBrk
        IF ppBrk = 1 THEN ppN = 2 ELSE ppN = 6
        FOR ppK = 1 TO ppN : SPK_Push SPK_SIL, 0 : NEXT ppK
    END SUB

    ' The word just queued from spkWStart: its trailing pause and its word record (for the highlight).
    SUB SPK_EndWord(ewStart AS INTEGER, ewText AS STRING)
        DIM ewI AS INTEGER, ewN AS INTEGER
        SPK_Push SPK_SIL, 0
        IF spkWordCount < SPK_MAX_WORDS THEN
            spkWordStart(spkWordCount) = ewStart
            spkWordEnd(spkWordCount) = spkPhoneCount - 1
            spkWordText$(spkWordCount) = ewText
            FOR ewI = 0 TO spkWordCount - 1
                IF spkWordText$(ewI) = ewText THEN ewN = ewN + 1
            NEXT ewI
            spkWordOcc(spkWordCount) = ewN
            spkWordCount = spkWordCount + 1
        END IF
    END SUB

    ' ============================================================
    ' Queue a raw ARPAbet sequence, bypassing the dictionary: "B IH1 T | B EH1 T ." (vowels carry
    ' their stress digit, 0 when left out). | ends a word, and , ; : . ! ? are SPK_Say's clause and
    ' sentence breaks, so the pitch is planned as SPK_Say plans it. For tuning and testing the voice;
    ' the game speaks through SPK_Say. spkPhErr: "" or the first token that is not a phoneme (left out).
    ' ============================================================
    SUB SPK_SayPhones(sphText AS STRING)
        DIM sphS AS STRING, sphI AS INTEGER, sphC AS STRING, sphRest AS STRING, sphP AS INTEGER
        DIM sphTok AS STRING, sphId AS INTEGER, sphSt AS INTEGER, sphW0 AS INTEGER, sphWTxt AS STRING
        SPK_SayReset
        spkPhErr = ""
        FOR sphI = 1 TO LEN(sphText)
            sphC = MID$(sphText, sphI, 1)
            IF INSTR("|,;:.!?", sphC) > 0 THEN sphS = sphS + " " + sphC + " " ELSE sphS = sphS + UCASE$(sphC)
        NEXT sphI
        sphRest = sphS + " |"
        sphW0 = -1
        DO WHILE LEN(sphRest) > 0
            sphRest = LTRIM$(sphRest)
            sphP = INSTR(sphRest, " ")
            IF sphP > 0 THEN sphTok = LEFT$(sphRest, sphP - 1) : sphRest = MID$(sphRest, sphP + 1) ELSE sphTok = sphRest : sphRest = ""
            IF LEN(sphTok) > 0 THEN
                IF INSTR("|,;:.!?", sphTok) > 0 THEN
                    IF sphW0 >= 0 THEN SPK_EndWord sphW0, sphWTxt : sphW0 = -1
                    SELECT CASE sphTok
                    CASE ",", ";", ":" : SPK_PushPause 1
                    CASE ".", "!" : SPK_PushPause 2
                    CASE "?" : SPK_PushPause 3
                    END SELECT
                ELSE
                    SPK_ParsePhone sphTok, sphId, sphSt
                    IF sphId = SPK_SIL OR sphSt > 2 OR (sphId > SPK_UW AND sphSt > 0) THEN
                        IF spkPhErr = "" THEN spkPhErr = sphTok
                    ELSE
                        IF sphW0 < 0 THEN sphW0 = spkPhoneCount : sphWTxt = ""
                        SPK_Push sphId, sphSt
                        IF LEN(sphWTxt) > 0 THEN sphWTxt = sphWTxt + " "
                        sphWTxt = sphWTxt + sphTok
                    END IF
                END IF
            END IF
        LOOP
        SPK_PlanPitch
    END SUB

    SUB SPK_Say(text AS STRING)
        DIM wrd AS STRING, rest AS STRING, p AS INTEGER, uc AS STRING
        DIM idx AS INTEGER, pi AS INTEGER
        DIM spkPpI AS INTEGER, spkPpOut AS STRING
        DIM spkWStart AS INTEGER
        DIM spkStem AS STRING, spkStemIdx AS INTEGER, spkStemFound AS INTEGER, spkLastPh AS INTEGER

        SPK_SayReset : spkSpelled = ""
        DIM spkTs AS LONG : spkTs = CLNG(TIMER * 1000) MOD 3600000  ' ms since last hour

        ' Pre-pass: replace punctuation with pause tokens before alpha stripping.
        ' Also eat apostrophes: a word-final 'S (possessive) -> POSSZ, a suffix on the stem; bare ' (contraction) -> nothing.
        ' Without this, "EMPIRE'S" splits into "EMPIRE" + "S" and S gets spelled.
        spkPpOut = "" : spkPpI = 1
        DO WHILE spkPpI <= LEN(text)
            IF MID$(text, spkPpI, 3) = "..." THEN
                spkPpOut = spkPpOut + " STOPPAUSE " : spkPpI = spkPpI + 3
            ELSEIF MID$(text, spkPpI, 1) = "." OR MID$(text, spkPpI, 1) = "!" THEN
                spkPpOut = spkPpOut + " STOPPAUSE " : spkPpI = spkPpI + 1
        ELSEIF MID$(text, spkPpI, 1) = "?" THEN
                spkPpOut = spkPpOut + " QSTPAUSE " : spkPpI = spkPpI + 1  ' a question rises (IN)
            ELSEIF MID$(text, spkPpI, 1) = "," OR MID$(text, spkPpI, 1) = ";" OR MID$(text, spkPpI, 1) = ":" THEN
                spkPpOut = spkPpOut + " CMAPAUSE " : spkPpI = spkPpI + 1
            ELSEIF MID$(text, spkPpI, 2) = "'s" OR MID$(text, spkPpI, 2) = "'S" THEN
                ' a possessive 'S at the end of a word is spoken as a suffix on the stem (POSSZ below); the stem is what is looked up
                IF spkPpI > 1 AND SPK_IsLetter%(MID$(text, spkPpI - 1, 1)) AND SPK_IsLetter%(MID$(text, spkPpI + 2, 1)) = 0 THEN spkPpOut = spkPpOut + " POSSZ "
                spkPpI = spkPpI + 2
            ELSEIF MID$(text, spkPpI, 1) = "'" THEN
                spkPpI = spkPpI + 1  ' strip bare apostrophe (contractions: don't->dont)
            ELSEIF MID$(text, spkPpI, 1) = "&" THEN
                spkPpOut = spkPpOut + " AND " : spkPpI = spkPpI + 1
            ELSEIF MID$(text, spkPpI, 1) = "-" AND spkPpI > 1 AND MID$(text, spkPpI - 1, 1) = " " AND spkPpI < LEN(text) AND MID$(text, spkPpI + 1, 1) = " " THEN
                spkPpOut = spkPpOut + " CMAPAUSE " : spkPpI = spkPpI + 1  ' space-hyphen-space = dash pause
            ELSE
                spkPpOut = spkPpOut + MID$(text, spkPpI, 1) : spkPpI = spkPpI + 1
            END IF
        LOOP

        uc = UCASE$(spkPpOut)
        ' Strip non-alpha characters except spaces (pause tokens survive as they're all alpha)
        DIM cleaned AS STRING : cleaned = ""
        DIM ci AS INTEGER
        FOR ci = 1 TO LEN(uc)
            DIM ch AS STRING : ch = MID$(uc, ci, 1)
            IF (ch >= "A" AND ch <= "Z") OR ch = " " THEN
                cleaned = cleaned + ch
            ELSE
                cleaned = cleaned + " "
            END IF
        NEXT ci

        rest = LTRIM$(RTRIM$(cleaned))
        DO WHILE LEN(rest) > 0
            rest = LTRIM$(rest)
            p = INSTR(rest, " ")
            IF p > 0 THEN
                wrd = LEFT$(rest, p - 1)
                rest = MID$(rest, p + 1)
            ELSE
                wrd = rest : rest = ""
            END IF

            IF LEN(wrd) = 0 THEN GOTO nextWord

            ' Punctuation pause tokens — inject silence instead of doing dict lookup
            IF wrd = "CMAPAUSE" THEN SPK_PushPause 1 : GOTO nextWord
            IF wrd = "STOPPAUSE" THEN SPK_PushPause 2 : GOTO nextWord
            IF wrd = "QSTPAUSE" THEN SPK_PushPause 3 : GOTO nextWord
            IF wrd = "PARSPAUSE" THEN SPK_PushPause 2 : GOTO nextWord  ' paragraph break
            IF wrd = "POSSZ" THEN
                ' the possessive suffix joins the word just queued, before its trailing silence
                IF spkWordCount > 0 AND spkPhoneCount > 1 THEN
                    IF spkPhones(spkPhoneCount - 1) = SPK_SIL AND spkWordEnd(spkWordCount - 1) = spkPhoneCount - 1 THEN
                        spkPhoneCount = spkPhoneCount - 1
                        SPK_AppendSuffix spkPhones(spkPhoneCount - 1)
                        SPK_Push SPK_SIL, 0
                        spkWordEnd(spkWordCount - 1) = spkPhoneCount - 1
                    END IF
                END IF
                GOTO nextWord
            END IF

            spkWStart = spkPhoneCount
            SPK_DictFind wrd, idx
            IF idx >= 0 THEN
                FOR pi = 0 TO spkDictPhoneLen(idx) - 1
                    IF spkPhoneCount < SPK_PHONE_MAX THEN
                        spkPhones(spkPhoneCount) = spkDictPh(idx, pi)
                        spkStress(spkPhoneCount) = spkDictSt(idx, pi)
                        spkPhoneCount = spkPhoneCount + 1
                    END IF
                NEXT pi
            ELSE
                ' Plural fallback: strip trailing S and try stem; if found, append correct S allophone.
                spkStemFound = 0
                IF LEN(wrd) > 1 AND RIGHT$(wrd, 1) = "S" THEN
                    spkStem = LEFT$(wrd, LEN(wrd) - 1)
                    SPK_DictFind spkStem, spkStemIdx
                    IF spkStemIdx >= 0 THEN
                        spkStemFound = -1
                        FOR pi = 0 TO spkDictPhoneLen(spkStemIdx) - 1
                            IF spkPhoneCount < SPK_PHONE_MAX THEN
                                spkPhones(spkPhoneCount) = spkDictPh(spkStemIdx, pi)
                                spkStress(spkPhoneCount) = spkDictSt(spkStemIdx, pi)
                                spkPhoneCount = spkPhoneCount + 1
                            END IF
                        NEXT pi
                        spkLastPh = spkDictPh(spkStemIdx, spkDictPhoneLen(spkStemIdx) - 1)
                        SPK_AppendSuffix spkLastPh
                    END IF
                END IF
                ' IES plural fallback: strip IES, append Y, try stem (GRANARIES->GRANARY).
                ' IY ending is always voiced so the allophone is always Z.
                IF spkStemFound = 0 AND LEN(wrd) > 3 AND RIGHT$(wrd, 3) = "IES" THEN
                    spkStem = LEFT$(wrd, LEN(wrd) - 3) + "Y"
                    SPK_DictFind spkStem, spkStemIdx
                    IF spkStemIdx >= 0 THEN
                        spkStemFound = -1
                        FOR pi = 0 TO spkDictPhoneLen(spkStemIdx) - 1
                            IF spkPhoneCount < SPK_PHONE_MAX THEN
                                spkPhones(spkPhoneCount) = spkDictPh(spkStemIdx, pi)
                                spkStress(spkPhoneCount) = spkDictSt(spkStemIdx, pi)
                                spkPhoneCount = spkPhoneCount + 1
                            END IF
                        NEXT pi
                        IF spkPhoneCount < SPK_PHONE_MAX THEN spkPhones(spkPhoneCount) = SPK_Z : spkStress(spkPhoneCount) = 0 : spkPhoneCount = spkPhoneCount + 1
                    END IF
                END IF
                IF spkStemFound = 0 THEN SPK_SpellWord wrd : spkSpelled = LTRIM$(spkSpelled + " " + wrd)
            END IF

            SPK_EndWord spkWStart, wrd   ' inter-word silence and the word boundary record (it includes the trailing SIL so the indicator stays up)

            nextWord:
        LOOP
        SPK_PlanPitch
    END SUB

    ' ============================================================
    ' Returns 1 if speech is still playing, 0 if silent.
    ' ============================================================
    ' Compute next speech sample into spkSampleOut.  Call once per audio sample.
    ' snd.bas reads spkSampleOut directly after calling SPK_Advance.
    ' ============================================================
    SUB SPK_Advance()
        DIM spaI AS INTEGER
        IF spkHold THEN
            spkSampleOut = 0.0   ' held: no synthesis, spkSynthTotal stays put so the heard position is pinned
        ELSE
            FOR spaI = 1 TO spkTimeScale
                SPK_AdvanceOne
            NEXT spaI
        END IF
        spkOutTotal = spkOutTotal + 1
        spkSynthAt(spkOutTotal AND (SPK_RING - 1)) = spkSynthTotal
    END SUB

    ' One synthesizer sample (SPK_Advance runs spkTimeScale of these per output sample).
    SUB SPK_AdvanceOne() STATIC  ' STATIC: its locals are not set up again on every call (once per synth sample)
        DIM phoneID AS INTEGER, stress AS INTEGER, dur AS LONG
        DIM env AS SINGLE, s AS SINGLE, t AS SINGLE
        DIM wIdx AS INTEGER, wNext AS INTEGER, wFrac AS SINGLE
        DIM newBuzz AS SINGLE, prevBuzz AS SINGLE, blendT AS SINGLE, buzz AS SINGLE
        DIM nx AS SINGLE, hy AS SINGLE, gv AS SINGLE
        DIM diphT AS SINGLE, diphA AS SINGLE, diphB AS SINGLE
        DIM e2 AS SINGLE, g AS SINGLE, gt AS SINGLE, nb AS SINGLE, pb AS SINGLE, ry AS SINGLE, rel AS LONG, stp AS SINGLE, vfA AS SINGLE

        IF spkPhoneIdx >= spkPhoneCount THEN
            spkSampleOut = 0.0
            EXIT SUB
        END IF

        phoneID = spkPhones(spkPhoneIdx)
        stress  = spkStress(spkPhoneIdx)
        dur     = SPK_PhoneDur&(phoneID, stress)

        IF spkSamplePos = 0 THEN SPK_BuildWave phoneID, stress

        IF spkFx(SPK_FX_GL) = 0 THEN
            ' Amplitude envelope: 10ms fade in/out (overridden to 1.0 during voiced crossfade)
            IF spkSamplePos < SPK_FADE THEN
                env = spkSamplePos / SPK_FADE
            ELSEIF spkSamplePos > dur - SPK_FADE THEN
                env = (dur - spkSamplePos) / SPK_FADE
                IF env < 0 THEN env = 0
            ELSE
                env = 1.0
            END IF
        ELSE
            ' GL: no fade at an edge joined to a voiced neighbour
            env = 1.0
            IF spkFadeIn AND spkSamplePos < SPK_FADE THEN env = spkSamplePos / SPK_FADE
            IF spkFadeOut AND spkSamplePos > dur - SPK_FADE THEN
                e2 = (dur - spkSamplePos) / SPK_FADE : IF e2 < 0 THEN e2 = 0
                IF e2 < env THEN env = e2
            END IF
        END IF

        ' Wavetable read with linear interpolation
        wIdx  = INT(spkWavePhase)
        wFrac = spkWavePhase - wIdx
        wNext = (wIdx + 1) AND (SPK_WAVE_LEN - 1)
        IF spkDiEnd(phoneID) >= 0 THEN
            ' Diphthong: glide from onset wavetable to target vowel wavetable
            diphT = spkSamplePos / dur : IF diphT > 1.0 THEN diphT = 1.0
            diphT = SPK_DiT!(phoneID, diphT)
            diphA = spkWave(wIdx) + wFrac * (spkWave(wNext) - spkWave(wIdx))
            diphB = spkWaveB(wIdx) + wFrac * (spkWaveB(wNext) - spkWaveB(wIdx))
            newBuzz = diphA + diphT * (diphB - diphA)
        ELSE
            newBuzz = spkWave(wIdx) + wFrac * (spkWave(wNext) - spkWave(wIdx))
        END IF

        stp = spkWaveStep
        g = spkGainB
        IF spkFx(SPK_FX_GL) AND phoneID <= SPK_YW THEN
            ' GL: glide toward the next obstruent's locus at the end, in from the previous sound at the start
            buzz = newBuzz
            IF spkTrOn THEN
                buzz = SPK_TrBuzz!(wIdx, wNext, wFrac)   ' #452: the formants move instead
            ELSEIF spkGlOut > 0 AND spkSamplePos > dur - spkGlOut THEN
                nb = spkWaveNext(wIdx) + wFrac * (spkWaveNext(wNext) - spkWaveNext(wIdx))
                gt = (spkSamplePos - (dur - spkGlOut)) / spkGlOut
                buzz = buzz + gt * (nb - buzz)
            END IF
            IF spkSamplePos < spkGlIn THEN
                gt = spkSamplePos / spkGlIn
                IF spkTrOn = 0 THEN
                    pb = spkWavePrev(wIdx) + wFrac * (spkWavePrev(wNext) - spkWavePrev(wIdx))
                    buzz = pb + gt * (buzz - pb)
                END IF
                g = spkGainA + gt * (spkGainB - spkGainA)
                IF spkPk(SPK_PK_GPITCH) >= 0.5 THEN stp = spkStepPrev + gt * (spkStepCur - spkStepPrev)
            END IF
        ' Coarticulation: crossfade from previous phoneme's wavetable during fade-in.
        ' Only voiced->voiced transitions; unvoiced onset keeps its own fade-in envelope.
        ' env is NOT overridden: the outgoing phoneme fades to ~0 at its end, so env=1.0
        ' here would cause a discontinuity (click) when the new phoneme jumps to full
        ' amplitude. The normal fade-in ramps from 0; the wavetable blend handles timbre.
        ELSEIF spkSamplePos < SPK_FADE AND spkF1(spkPrevPhoneID) > 0 AND spkF1(phoneID) > 0 THEN
            prevBuzz = spkWavePrev(wIdx) + wFrac * (spkWavePrev(wNext) - spkWavePrev(wIdx))
            blendT = spkSamplePos / SPK_FADE
            buzz = prevBuzz + blendT * (newBuzz - prevBuzz)
        ELSE
            buzz = newBuzz
        END IF

        spkWavePhase = spkWavePhase + stp
        IF spkWavePhase >= SPK_WAVE_LEN THEN spkWavePhase = spkWavePhase - SPK_WAVE_LEN

        SELECT CASE phoneID
        CASE SPK_AA TO SPK_UW, SPK_L TO SPK_YW
            IF spkNasal THEN
                ' NL: nasal murmur, the buzz low-passed at ~600 Hz
                IF spkLpInit THEN spkLpY = buzz : spkLpInit = 0 ELSE spkLpY = spkLpY + spkNasK * (buzz - spkLpY)
                IF spkProto(SPK_PR_NLP) AND spkSamplePos < spkGlIn THEN
                    ' #475: the low-pass fades in over the glide in, so the formant movement into the nasal is heard
                    gt = spkSamplePos / spkGlIn
                    s = (buzz + gt * (spkLpY - buzz)) * g
                ELSE
                    s = spkLpY * g
                END IF
            ELSE
                s = buzz * g
            END IF
        CASE SPK_DH, SPK_V, SPK_Z, SPK_ZH
            ' Voiced fricatives: formant buzz + HP-filtered noise component
            nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
            IF spkProto(SPK_PR_VF) THEN
                ' prototype (#455): the buzz low-passed to a voicing bar, the noise pulsed at F0
                IF spkLpInit THEN spkLpY = buzz : spkLpInit = 0 ELSE spkLpY = spkLpY + spkVfK * (buzz - spkLpY)
                vfA = 1 - SPK_VF_AM * (0.5 - 0.5 * spkTrSin(wIdx))
                IF spkFx(SPK_FX_FR) AND (phoneID = SPK_Z OR phoneID = SPK_ZH) THEN
                    IF spkSbOn THEN ry = SPK_SbNoise!(nx) ELSE ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                    s = spkLpY * SPK_VF_BUZZ + ry * spkFm(SPK_FM_LZN) * SPK_VF_ZNOISE * vfA
                ELSE
                    hy = (1.0 + spkHpCoeff) * 0.5 * (nx - spkHpX1) + spkHpCoeff * spkHpY1
                    spkHpX1 = nx : spkHpY1 = hy
                    s = spkLpY * SPK_VF_BUZZ + hy * spkFm(SPK_FM_LVFN) * SPK_VF_NOISE * vfA
                END IF
            ELSEIF spkFx(SPK_FX_FR) AND (phoneID = SPK_Z OR phoneID = SPK_ZH) THEN
                IF spkSbOn THEN ry = SPK_SbNoise!(nx) ELSE ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                s = buzz * spkFm(SPK_FM_LVFB) + ry * spkFm(SPK_FM_LZN)
            ELSE
                hy = (1.0 + spkHpCoeff) * 0.5 * (nx - spkHpX1) + spkHpCoeff * spkHpY1
                spkHpX1 = nx : spkHpY1 = hy
                s = buzz * spkFm(SPK_FM_LVFB) + hy * spkFm(SPK_FM_LVFN)
            END IF
        CASE SPK_B, SPK_D, SPK_G
            IF spkFx(SPK_FX_BU) = 0 THEN
                t = spkSamplePos / dur
                IF t < 0.60 THEN
                    s = buzz * spkFm(SPK_FM_LVB)
                ELSE
                    s = buzz * spkFm(SPK_FM_GVST)
                END IF
            ELSEIF spkSamplePos < spkRelAt THEN
                IF spkProto(SPK_PR_VB) THEN
                    ' #477: the voice bar low-passed to a hum, so the closure has no formants to be heard as M N L
                    IF spkLpInit THEN spkLpY = buzz : spkLpInit = 0 ELSE spkLpY = spkLpY + spkVfK * (buzz - spkLpY)
                    s = spkLpY * SPK_VB_LEVEL
                ELSE
                    s = buzz * spkFm(SPK_FM_LVB)   ' voice bar during the closure
                END IF
            ELSE
                ' BU: a short place-shaped release burst, voicing straight after it (short VOT)
                rel = spkSamplePos - spkRelAt
                gv = 1 : IF rel < spkGVot THEN gv = rel / spkGVot : buzz = buzz * gv   ' #519: G's voicing fades in after the burst
                s = buzz * spkFm(SPK_FM_GVST)
                IF spkVstOn THEN s = s * SPK_VST_TAIL * (1 - rel / (dur - spkRelAt))   ' #477: no vowel-like buzz after a final B D G
                IF rel < spkBURSTV THEN
                    nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
                    ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                    s = s + ry * spkFm(SPK_FM_LVBU) * spkGLv * (1.0 - rel / spkBURSTV)
                END IF
                IF spkPrRel THEN
                    ' prototype (#447): the buzz and its level glide from the locus to the next sound
                    gt = rel / (dur - spkRelAt)
                    IF spkTrOn THEN
                        ' #452: from the onset's formants to the next sound's
                        nb = SPK_TrBuzz!(wIdx, wNext, wFrac)
                        IF gv < 1 THEN nb = nb * gv
                        s = s + nb * (spkFm(SPK_FM_GVST) + gt * (spkGainNx - spkFm(SPK_FM_GVST))) - buzz * spkFm(SPK_FM_GVST)
                    ELSE
                        nb = spkWaveNext(wIdx) + wFrac * (spkWaveNext(wNext) - spkWaveNext(wIdx))
                        IF gv < 1 THEN nb = nb * gv
                        s = s + (buzz + gt * (nb - buzz)) * (spkFm(SPK_FM_GVST) + gt * (spkGainNx - spkFm(SPK_FM_GVST))) - buzz * spkFm(SPK_FM_GVST)
                    END IF
                END IF
            END IF
        CASE SPK_F, SPK_S, SPK_SH, SPK_TH, SPK_HH
            ' HP-filtered white noise; cutoff set per-phoneme in SPK_BuildWave
            nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
            IF spkFx(SPK_FX_FR) AND (phoneID = SPK_S OR phoneID = SPK_SH) THEN
                ' FR: S peaks at ~5.5 kHz, SH at ~2.8 kHz
                IF spkSbOn THEN ry = SPK_SbNoise!(nx) ELSE ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                IF phoneID = SPK_S THEN s = ry * spkFm(SPK_FM_LSN) ELSE s = ry * spkFm(SPK_FM_LSHN)
            ELSEIF spkPrOn THEN
                s = SPK_PrNoise!(nx) * spkFm(SPK_FM_LFN)   ' prototype HH (#447): the next sound whispered
            ELSE
                hy = (1.0 + spkHpCoeff) * 0.5 * (nx - spkHpX1) + spkHpCoeff * spkHpY1
                spkHpX1 = nx : spkHpY1 = hy
                s = hy * spkFm(SPK_FM_LFN)
            END IF
        CASE SPK_P, SPK_T, SPK_K
            ' Closure (0-55%) → silence; release (55-100%) → aspirated HP-filtered noise.
            ' Burst HP coeff set per place of articulation in SPK_BuildWave:
            '   P=bilabial(low cutoff), T=alveolar(high/hissy), K=velar(mid).
            ' Filter starts from cold state (reset in SPK_BuildWave) so the onset
            ' has a natural transient click at the moment of release.
            IF spkFx(SPK_FX_BU) = 0 THEN
                t = spkSamplePos / dur
                IF t < 0.55 THEN
                    s = 0.0
                ELSE
                    nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
                    hy = (1.0 + spkHpCoeff) * 0.5 * (nx - spkHpX1) + spkHpCoeff * spkHpY1
                    spkHpX1 = nx : spkHpY1 = hy
                    s = hy * 0.30
                END IF
            ELSEIF spkSamplePos < spkRelAt THEN
                s = 0.0
            ELSE
                ' BU: ~6 ms burst through the place resonator, then fading aspiration
                nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
                rel = spkSamplePos - spkRelAt
                IF rel < spkBURST THEN
                    ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                    s = ry * spkFm(SPK_FM_LBU) * spkKLv * (1.0 - spkFm(SPK_FM_LBUD) * rel / spkBURST)
                ELSEIF spkPrOn THEN
                    ' prototype (#447): aspiration through the next sound's formants
                    gt = (rel - spkBURST) / (dur - spkRelAt - spkBURST + 1)
                    s = SPK_PrNoise!(nx) * (spkFm(SPK_FM_LASP) - spkFm(SPK_FM_LASPD) * gt)
                    IF spkAspPl > 0 THEN
                        ' #504: T's burst resonator too
                        ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                        s = s + ry * spkAspPl * (spkFm(SPK_FM_LASP) - spkFm(SPK_FM_LASPD) * gt)
                    END IF
                ELSE
                    hy = (1.0 + spkHpCoeff) * 0.5 * (nx - spkHpX1) + spkHpCoeff * spkHpY1
                    spkHpX1 = nx : spkHpY1 = hy
                    gt = (rel - spkBURST) / (dur - spkRelAt - spkBURST + 1)
                    s = hy * (spkFm(SPK_FM_LASP) - spkFm(SPK_FM_LASPD) * gt)
                END IF
                IF spkKmOn AND rel >= spkBURST AND rel < (SPK_KM_N - 1) * spkKmGap + spkKmLen THEN
                    ' #487: a later release transient through the burst resonator
                    gt = rel MOD spkKmGap
                    IF gt < spkKmLen AND rel >= spkKmGap THEN
                        ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                        s = s + ry * spkFm(SPK_FM_LBU) * spkKLv * SPK_KM_LV ^ (rel \ spkKmGap) * (1.0 - spkFm(SPK_FM_LBUD) * gt / spkKmLen)
                    END IF
                END IF
            END IF
        CASE SPK_CH, SPK_JH
            IF spkProto(SPK_PR_AF) AND spkFx(SPK_FX_FR) THEN
                ' prototype (#455): JH voiced through its closure; after the release SH-like frication that rises
                IF phoneID = SPK_JH THEN
                    IF spkLpInit THEN spkLpY = buzz : spkLpInit = 0 ELSE spkLpY = spkLpY + spkVfK * (buzz - spkLpY)
                END IF
                IF spkSamplePos < spkRelAt THEN
                    s = 0.0 : IF phoneID = SPK_JH THEN s = spkLpY * spkFm(SPK_FM_LVB)
                ELSE
                    nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
                    IF spkSbOn THEN ry = SPK_SbNoise!(nx) ELSE ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                    rel = spkSamplePos - spkRelAt
                    gt = rel / ((dur - spkRelAt) * SPK_AF_RISE) : IF gt > 1 THEN gt = 1
                    s = ry * SPK_AF_NOISE * (SPK_AF_START + (1 - SPK_AF_START) * gt)
                    IF spkFx(SPK_FX_BU) AND rel < spkBURST THEN s = s * SPK_AF_ONSET
                    IF phoneID = SPK_JH THEN s = s * (1 - SPK_VF_AM * (0.5 - 0.5 * spkTrSin(wIdx))) + spkLpY * SPK_VF_BUZZ
                END IF
            ELSEIF spkFx(SPK_FX_FR) = 0 AND spkFx(SPK_FX_BU) = 0 THEN
                t = spkSamplePos / dur
                IF t < 0.40 THEN s = 0.0 _
            ELSE s = (RNG!(RNG_AUDIO) * 2.0 - 1.0) * 0.20
            ELSEIF spkSamplePos < spkRelAt THEN
                s = 0.0
            ELSE
                nx = RNG!(RNG_AUDIO) * 2.0 - 1.0
                IF spkFx(SPK_FX_FR) THEN
                    IF spkSbOn THEN ry = SPK_SbNoise!(nx) ELSE ry = spkRG * nx + spkRA1 * spkRY1 - spkRA2 * spkRY2 : spkRY2 = spkRY1 : spkRY1 = ry
                    s = ry * spkFm(SPK_FM_LAFN)
                    IF phoneID = SPK_JH THEN s = s + buzz * spkFm(SPK_FM_LJHV)
                ELSE
                    s = nx * spkFm(SPK_FM_LAFN)
                END IF
                IF spkFx(SPK_FX_BU) AND spkSamplePos - spkRelAt < spkBURST THEN s = s * spkFm(SPK_FM_LAFO)
            END IF
        CASE ELSE
            s = 0.0
        END SELECT

        spkSampleOut = s * env * spkFm(SPK_FM_LOUT)

        spkSynthTotal = spkSynthTotal + 1
        spkSamplePos = spkSamplePos + 1
        IF spkSamplePos >= dur THEN
            spkSamplePos = 0
            spkPrevPhoneID = phoneID  ' track what's now in spkWavePrev for next blend
            spkPhoneIdx    = spkPhoneIdx + 1
        END IF
    END SUB

    ' ============================================================
    ' Load baked dictionary from embedded SPEECHDICT data.
    ' Expects lines: "WORD PH1 PH2 ..." (# comment / blank = skip).
    ' Words must be in alphabetical order for binary search.
    ' ============================================================
    SUB SPK_LoadDict()
        DIM dat AS STRING, ln AS STRING, rest AS STRING
        DIM p AS INTEGER, tok AS STRING
        DIM phID AS INTEGER, stress AS INTEGER
        DIM pi AS INTEGER, lp AS INTEGER
        DIM dw AS STRING, phones AS STRING, pr AS STRING, pp AS INTEGER
        DIM valid AS INTEGER

        dat  = _EMBEDDED$("SPEECHDICT")
        rest = dat
        spkDictCount = 0

        DO WHILE LEN(rest) > 0
            ' Extract one line
            p = INSTR(rest, CHR$(10))
            IF p > 0 THEN
                ln   = LEFT$(rest, p - 1)
                rest = MID$(rest, p + 1)
            ELSE
                ln = rest : rest = ""
            END IF
            ln = RTRIM$(ln)
            IF LEN(ln) > 0 THEN
                IF RIGHT$(ln, 1) = CHR$(13) THEN ln = LEFT$(ln, LEN(ln) - 1)
            END IF

            valid = -1
            IF LEN(ln) = 0 THEN valid = 0
            IF valid AND LEFT$(ln, 1) = "#" THEN valid = 0
            IF valid AND spkDictCount >= SPK_DICT_MAX THEN valid = 0

            IF valid THEN
                lp = INSTR(ln, " ")
                IF lp = 0 THEN valid = 0
            END IF

            IF valid THEN
                dw     = LEFT$(ln, lp - 1)
                phones = MID$(ln, lp + 1)
                spkDictWord(spkDictCount) = dw
                pi = 0
                pr = phones
                DO WHILE LEN(pr) > 0
                    pr = LTRIM$(pr)
                    pp = INSTR(pr, " ")
                    IF pp > 0 THEN
                        tok = LEFT$(pr, pp - 1)
                        pr  = MID$(pr, pp + 1)
                    ELSE
                        tok = pr : pr = ""
                    END IF
                    IF LEN(tok) > 0 AND pi < 16 THEN
                        SPK_ParsePhone tok, phID, stress
                        spkDictPh(spkDictCount, pi) = phID
                        spkDictSt(spkDictCount, pi) = stress
                        pi = pi + 1
                    END IF
                LOOP
                spkDictPhoneLen(spkDictCount) = pi
                spkDictCount = spkDictCount + 1
            END IF
        LOOP
    END SUB
