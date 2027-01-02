' speechcfg.bas -- assets/config/speech.ini: the IN prosody knobs and the six clarity-feature switches
' of speech.bas (#236), their labels, and writing them back
'
'   ok = SPK_ProsodyLoad%(src$)   read speech.ini text over the defaults SPK_Init set; 0 and
'                                 spkCfgErr on an unknown or out-of-range value (defaults kept)
'   out$ = SPK_ProsodySave$(src$) src$ with every knob and feature switch rewritten to its current
'                                 value in place (comments and layout stay; a missing key is appended)
'   SPK_PrKey$(p), SPK_PrName$(p), SPK_PrDesc$(p)   the prototype switches spkProto (#447, #453, #452): proto_* keys,
'                                 SPK_Init's default (spkPrDef) when missing, and appended on save only when not the default
'   SPK_PkName$(k), SPK_PkDesc$(k), SPK_FxName$(f), SPK_FxDesc$(f)   full names and one-line help
'   SPK_Num$(v)                   a value as short text (at most two decimals)
'   SPK_PkInactive$(k)            "" or the reason knob k has no effect under the current switches and knobs
'   SPK_VoiceSet v, semi!         voice v's shift, clamped to SPK_VOICE_LO..SPK_VOICE_HI with a warning (#623); the
'                                 voice.<id> keys are read by SPK_ProsodyLoad% and written back in place, never appended
' Needs config.bas (CFG_Parse$, CFG_Get$) and speech.bas.

Dim Shared spkCfgErr As String

Function SPK_PkName$ (spnK As Integer)
    Select Case spnK
        Case SPK_PK_STEP: SPK_PkName$ = "Pitch step (semitones)"
        Case SPK_PK_DECL: SPK_PkName$ = "Declination per word (semitones)"
        Case SPK_PK_ACC: SPK_PkName$ = "Accent size (semitones)"
        Case SPK_PK_NACC: SPK_PkName$ = "Accents per phrase"
        Case SPK_PK_FALL: SPK_PkName$ = "Final fall (semitones)"
        Case SPK_PK_RISE: SPK_PkName$ = "Rise (semitones)"
        Case SPK_PK_SPREAD: SPK_PkName$ = "Stress pitch spread"
        Case SPK_PK_GPITCH: SPK_PkName$ = "Glide pitch"
        Case SPK_PK_LIQ: SPK_PkName$ = "Liquid glide length"
        Case SPK_PK_LOUD: SPK_PkName$ = "Unstressed loudness drop (dB)"
        Case Else: SPK_PkName$ = ""
    End Select
End Function

Function SPK_PkDesc$ (spdK As Integer)
    Select Case spdK
        Case SPK_PK_STEP: SPK_PkDesc$ = "Every pitch is a multiple of this; larger is blockier"
        Case SPK_PK_DECL: SPK_PkDesc$ = "Each word is this much lower than the one before"
        Case SPK_PK_ACC: SPK_PkDesc$ = "How far the accented words are raised"
        Case SPK_PK_NACC: SPK_PkDesc$ = "How many words of each clause are accented"
        Case SPK_PK_FALL: SPK_PkDesc$ = "Drop on the last word before a full stop or the end"
        Case SPK_PK_RISE: SPK_PkDesc$ = "Lift on the last word before , ; : (? lifts 1.5 times)"
        Case SPK_PK_SPREAD: SPK_PkDesc$ = "Pitch of stressed vowels in a word: 0 flat, 1 wide"
        Case SPK_PK_GPITCH: SPK_PkDesc$ = "On slides pitch over a formant glide, off steps it"
        Case SPK_PK_LIQ: SPK_PkDesc$ = "Glide into a vowel after L R W Y, times the normal"
        Case SPK_PK_LOUD: SPK_PkDesc$ = "Unstressed vowels are this much quieter"
        Case Else: SPK_PkDesc$ = ""
    End Select
End Function

' The speech.ini key of clarity feature spkFx(spfF)
Function SPK_FxKey$ (spfF As Integer)
    Select Case spfF
        Case SPK_FX_GL: SPK_FxKey$ = "feature_glides"
        Case SPK_FX_BU: SPK_FxKey$ = "feature_bursts"
        Case SPK_FX_FR: SPK_FxKey$ = "feature_fricatives"
        Case SPK_FX_NL: SPK_FxKey$ = "feature_nasals_liquids"
        Case SPK_FX_HB: SPK_FxKey$ = "feature_bright_tables"
        Case SPK_FX_IN: SPK_FxKey$ = "feature_intonation"
        Case Else: SPK_FxKey$ = ""
    End Select
End Function

Function SPK_FxName$ (spxF As Integer)
    Select Case spxF
        Case SPK_FX_GL: SPK_FxName$ = "Glides"
        Case SPK_FX_BU: SPK_FxName$ = "Stop bursts"
        Case SPK_FX_FR: SPK_FxName$ = "Fricatives"
        Case SPK_FX_NL: SPK_FxName$ = "Nasals and liquids"
        Case SPK_FX_HB: SPK_FxName$ = "Bright tables"
        Case SPK_FX_IN: SPK_FxName$ = "Intonation"
        Case Else: SPK_FxName$ = ""
    End Select
End Function

Function SPK_FxDesc$ (spyF As Integer)
    Select Case spyF
        Case SPK_FX_GL: SPK_FxDesc$ = "Formants glide between sounds, no level notch"
        Case SPK_FX_BU: SPK_FxDesc$ = "Stops get a burst shaped by place of articulation"
        Case SPK_FX_FR: SPK_FxDesc$ = "S, Z, SH, CH are shaped hiss, not plain noise"
        Case SPK_FX_NL: SPK_FxDesc$ = "Nasal murmur, liquids a little below the vowels"
        Case SPK_FX_HB: SPK_FxDesc$ = "Harmonics up to about 5 kHz instead of 3 kHz"
        Case SPK_FX_IN: SPK_FxDesc$ = "Phrase pitch: declination, accents, falls and rises"
        Case Else: SPK_FxDesc$ = ""
    End Select
End Function

' The speech.ini key of consonant-source switch spkProto(sprP) (#447, #453)
Function SPK_PrKey$ (sprP As Integer)
    Select Case sprP
        Case SPK_PR_HH: SPK_PrKey$ = "proto_hh_vowel"
        Case SPK_PR_BDG: SPK_PrKey$ = "proto_bdg_release"
        Case SPK_PR_ASP: SPK_PrKey$ = "proto_aspiration_vowel"
        Case SPK_PR_NAS: SPK_PrKey$ = "proto_nasal_place"
        Case SPK_PR_TR: SPK_PrKey$ = "proto_formant_transitions"
        Case SPK_PR_VF: SPK_PrKey$ = "proto_voiced_fricatives"
        Case SPK_PR_AF: SPK_PrKey$ = "proto_affricates"
        Case SPK_PR_SB: SPK_PrKey$ = "proto_sibilants"
        Case SPK_PR_NGO: SPK_PrKey$ = "proto_nasal_glide_out"
        Case SPK_PR_NLP: SPK_PrKey$ = "proto_nasal_onset"
        Case SPK_PR_VEL: SPK_PrKey$ = "proto_velar_locus"
        Case SPK_PR_VB: SPK_PrKey$ = "proto_voice_bar"
        Case SPK_PR_VST: SPK_PrKey$ = "proto_voiced_stop_tail"
        Case SPK_PR_VD: SPK_PrKey$ = "proto_vowel_durations"
        Case SPK_PR_DIH: SPK_PrKey$ = "proto_diphthong_onset"
        Case SPK_PR_KC: SPK_PrKey$ = "proto_k_compact_burst"
        Case SPK_PR_KM: SPK_PrKey$ = "proto_k_multiple_burst"
        Case SPK_PR_TASP: SPK_PrKey$ = "proto_t_aspiration"
        Case SPK_PR_GC: SPK_PrKey$ = "proto_g_compact_burst"
        Case SPK_PR_GV: SPK_PrKey$ = "proto_g_voice_onset"
        Case Else: SPK_PrKey$ = ""
    End Select
End Function

Function SPK_PrName$ (spqP As Integer)
    Select Case spqP
        Case SPK_PR_HH: SPK_PrName$ = "Proto: HH as vowel"
        Case SPK_PR_BDG: SPK_PrName$ = "Proto: B D G release"
        Case SPK_PR_ASP: SPK_PrName$ = "Proto: P T K aspiration"
        Case SPK_PR_NAS: SPK_PrName$ = "Proto: N NG brighter"
        Case SPK_PR_TR: SPK_PrName$ = "Proto: formant transitions"
        Case SPK_PR_VF: SPK_PrName$ = "Proto: voiced fricatives"
        Case SPK_PR_AF: SPK_PrName$ = "Proto: affricates"
        Case SPK_PR_SB: SPK_PrName$ = "Proto: sibilants"
        Case SPK_PR_NGO: SPK_PrName$ = "Proto: nasal glide out"
        Case SPK_PR_NLP: SPK_PrName$ = "Proto: nasal onset"
        Case SPK_PR_VEL: SPK_PrName$ = "Proto: velar locus"
        Case SPK_PR_VB: SPK_PrName$ = "Proto: voice bar"
        Case SPK_PR_VST: SPK_PrName$ = "Proto: voiced stop tail"
        Case SPK_PR_VD: SPK_PrName$ = "Proto: vowel durations"
        Case SPK_PR_DIH: SPK_PrName$ = "Proto: diphthong onset"
        Case SPK_PR_KC: SPK_PrName$ = "Proto: K compact burst"
        Case SPK_PR_KM: SPK_PrName$ = "Proto: K multiple burst"
        Case SPK_PR_TASP: SPK_PrName$ = "Proto: T aspiration"
        Case SPK_PR_GC: SPK_PrName$ = "Proto: G compact burst"
        Case SPK_PR_GV: SPK_PrName$ = "Proto: G voice onset"
        Case Else: SPK_PrName$ = ""
    End Select
End Function

Function SPK_PrDesc$ (spuP As Integer)
    Select Case spuP
        Case SPK_PR_HH: SPK_PrDesc$ = "HH is the next vowel whispered (#447)"
        Case SPK_PR_BDG: SPK_PrDesc$ = "B D G glide into the vowel at release"
        Case SPK_PR_ASP: SPK_PrDesc$ = "P T K aspiration shaped by the next vowel"
        Case SPK_PR_NAS: SPK_PrDesc$ = "N NG murmur keeps more F2 than M (off: worse)"
        Case SPK_PR_TR: SPK_PrDesc$ = "F1-F3 slide across a glide, not a crossfade (#452)"
        Case SPK_PR_VF: SPK_PrDesc$ = "DH V Z ZH: low voicing bar, noise pulsed at F0 (#455)"
        Case SPK_PR_AF: SPK_PrDesc$ = "CH JH: earlier release, longer rising SH-like hiss (#455)"
        Case SPK_PR_SB: SPK_PrDesc$ = "S Z SH ZH CH JH: high-passed hiss, broad peak; SH low (#466)"
        Case SPK_PR_NGO: SPK_PrDesc$ = "A vowel glides toward the next M N NG's place (#475)"
        Case SPK_PR_NLP: SPK_PrDesc$ = "M N NG: murmur low-pass fades in over the glide (#475)"
        Case SPK_PR_VEL: SPK_PrDesc$ = "G NG: locus and burst follow the vowel (#475)"
        Case SPK_PR_VB: SPK_PrDesc$ = "B D G: closure voicing low-passed to a hum (#477)"
        Case SPK_PR_VST: SPK_PrDesc$ = "B D G not before a sonorant: later release, voicing fades (#477)"
        Case SPK_PR_VD: SPK_PrDesc$ = "Vowels at their own length: long longer, lax shorter (#479)"
        Case SPK_PR_DIH: SPK_PrDesc$ = "AY AW OY hold their onset before the glide (#479)"
        Case SPK_PR_KC: SPK_PrDesc$ = "K: a narrow, louder burst, unlike T's (#487)"
        Case SPK_PR_KM: SPK_PrDesc$ = "K: two release transients after the burst (#487)"
        Case SPK_PR_TASP: SPK_PrDesc$ = "T: aspiration high, toward F3 and its burst peak (#504)"
        Case SPK_PR_GC: SPK_PrDesc$ = "G: a narrow burst, twice as loud (#519)"
        Case SPK_PR_GV: SPK_PrDesc$ = "G: voicing fades in over 20 ms after the burst (#519)"
        Case Else: SPK_PrDesc$ = ""
    End Select
End Function

Function SPK_Num$ (spmV As Single)
    Dim spmS As String
    spmS = LTrim$(Str$(Int(spmV * 100 + 0.5) / 100))
    If Left$(spmS, 1) = "." Then spmS = "0" + spmS
    If Left$(spmS, 2) = "-." Then spmS = "-0" + Mid$(spmS, 2)
    SPK_Num$ = spmS
End Function

' "" when knob spk is in play with the current switches and knobs, else a short reason it has no effect
Function SPK_PkInactive$ (spaK As Integer)
    SPK_PkInactive$ = ""
    If spaK = SPK_PK_GPITCH Then
        If spkFx(SPK_FX_GL) = 0 Then SPK_PkInactive$ = "no effect: needs Glides on"
    ElseIf spaK = SPK_PK_LIQ Then
        If spkFx(SPK_FX_GL) = 0 And spkFx(SPK_FX_NL) = 0 Then
            SPK_PkInactive$ = "no effect: needs Glides and Nasals and liquids on"
        ElseIf spkFx(SPK_FX_GL) = 0 Then
            SPK_PkInactive$ = "no effect: needs Glides on"
        ElseIf spkFx(SPK_FX_NL) = 0 Then
            SPK_PkInactive$ = "no effect: needs Nasals and liquids on"
        End If
    Else
        If spkFx(SPK_FX_IN) = 0 Then
            SPK_PkInactive$ = "no effect: needs Intonation on"
        ElseIf spaK = SPK_PK_ACC And spkPk(SPK_PK_NACC) < 0.5 Then
            SPK_PkInactive$ = "no effect: Accents per phrase is 0"
        End If
    End If
End Function

Function SPK_VoiceClamp! (vclId As String, vclV As Single)
    Dim vclR As Single
    vclR = vclV
    If vclR < SPK_VOICE_LO Then vclR = SPK_VOICE_LO
    If vclR > SPK_VOICE_HI Then vclR = SPK_VOICE_HI
    If vclR <> vclV Then DBG_Print "SPEECH WARNING: speech.ini voice." + vclId + "=" + SPK_Num$(vclV) + " clamped to " + SPK_Num$(vclR)
    SPK_VoiceClamp! = vclR
End Function

Sub SPK_VoiceSet (vsI As Integer, vsV As Single)
    If vsI >= 0 And vsI < spkVoiceN Then spkVoiceSemi(vsI) = SPK_VoiceClamp!(spkVoiceId(vsI), vsV)
End Sub

' The voice.<id>=semitones keys of parsed store svrStore; their number, or -1 and spkCfgErr.
Function SPK_VoicesRead% (svrStore As String, svrId() As String, svrSemi() As Single)
    Dim svrP As Long, svrQ As Long, svrE As Long, svrKey As String, svrTxt As String, svrN As Integer
    svrP = 1
    Do While svrP <= Len(svrStore)
        svrQ = InStr(svrP, svrStore, Chr$(1))
        svrE = InStr(svrQ + 1, svrStore, Chr$(2))
        svrKey = Mid$(svrStore, svrP, svrQ - svrP) : svrTxt = Mid$(svrStore, svrQ + 1, svrE - svrQ - 1)
        svrP = svrE + 1
        If Left$(svrKey, 6) = "voice." Then
            SPK_VoicesRead% = -1
            svrKey = Mid$(svrKey, 7)
            If svrKey = "" Or LCase$(svrKey) = "default" Then spkCfgErr = "speech.ini voice." + svrKey + ": not a voice name" : Exit Function
            If SPK_FmIsNum%(svrTxt) = 0 Then spkCfgErr = "speech.ini voice." + svrKey + ": not a number" : Exit Function
            If svrN >= SPK_VOICE_MAX Then spkCfgErr = "speech.ini: more than" + Str$(SPK_VOICE_MAX) + " voices" : Exit Function
            svrId(svrN) = svrKey : svrSemi(svrN) = SPK_VoiceClamp!(svrKey, Val(svrTxt))
            svrN = svrN + 1
        End If
    Loop
    SPK_VoicesRead% = svrN
End Function

Function SPK_ProsodyLoad% (splSrc As String)
    Dim splVn As Integer, splVid(0 To SPK_VOICE_MAX - 1) As String, splVs(0 To SPK_VOICE_MAX - 1) As Single
    Dim splStore As String, splI As Integer, splTxt As String, splV As Single, splNew(0 To SPK_PK_N - 1) As Single
    Dim splFx(0 To SPK_FX_N - 1) As Integer, splPr(0 To SPK_PR_N - 1) As Integer
    SPK_ProsodyLoad% = 0
    spkCfgErr = ""
    splStore = CFG_Parse$(splSrc)
    For splI = 0 To SPK_PK_N - 1
        splNew(splI) = spkPkDef(splI)
        splTxt = CFG_Get$(splStore, spkPkKey(splI))
        If Len(splTxt) > 0 Then
            splV = Val(splTxt)
            If splV < spkPkMin(splI) Or splV > spkPkMax(splI) Then
                spkCfgErr = "speech.ini " + spkPkKey(splI) + ":" + Str$(spkPkMin(splI)) + " to" + Str$(spkPkMax(splI))
                Exit Function
            End If
            splNew(splI) = splV
        End If
    Next splI
    For splI = 0 To SPK_FX_N - 1
        splFx(splI) = -1
        splTxt = CFG_Get$(splStore, SPK_FxKey$(splI))
        If Len(splTxt) > 0 Then
            If splTxt <> "0" And splTxt <> "1" Then
                spkCfgErr = "speech.ini " + SPK_FxKey$(splI) + ": 0 or 1"
                Exit Function
            End If
            splFx(splI) = (splTxt = "1")
        End If
    Next splI
    For splI = 0 To SPK_PR_N - 1
        splPr(splI) = spkPrDef(splI)
        splTxt = CFG_Get$(splStore, SPK_PrKey$(splI))
        If Len(splTxt) > 0 Then
            If splTxt <> "0" And splTxt <> "1" Then
                spkCfgErr = "speech.ini " + SPK_PrKey$(splI) + ": 0 or 1"
                Exit Function
            End If
            splPr(splI) = (splTxt = "1")
        End If
    Next splI
    splVn = SPK_VoicesRead%(splStore, splVid(), splVs())
    If splVn < 0 Then Exit Function
    spkVoiceN = splVn
    For splI = 0 To splVn - 1 : spkVoiceId(splI) = splVid(splI) : spkVoiceSemi(splI) = splVs(splI) : Next splI
    For splI = 0 To SPK_PK_N - 1 : spkPk(splI) = splNew(splI) : Next splI
    For splI = 0 To SPK_FX_N - 1 : spkFx(splI) = splFx(splI) : Next splI
    For splI = 0 To SPK_PR_N - 1 : spkProto(splI) = splPr(splI) : Next splI
    SPK_PlanPitch
    SPK_ProsodyLoad% = -1
End Function

' The line "key=value" for slot spiI: the knobs first, then the features, the prototypes and the voices
Function SPK_IniLine$ (spiI As Integer)
    If spiI < SPK_PK_N Then
        SPK_IniLine$ = spkPkKey(spiI) + "=" + SPK_Num$(spkPk(spiI))
    ElseIf spiI < SPK_PK_N + SPK_FX_N Then
        SPK_IniLine$ = SPK_FxKey$(spiI - SPK_PK_N) + "=" + LTrim$(Str$(-(spkFx(spiI - SPK_PK_N) <> 0)))
    ElseIf spiI >= SPK_PK_N + SPK_FX_N + SPK_PR_N Then
        SPK_IniLine$ = "voice." + spkVoiceId(spiI - SPK_PK_N - SPK_FX_N - SPK_PR_N) + "=" + SPK_Num$(spkVoiceSemi(spiI - SPK_PK_N - SPK_FX_N - SPK_PR_N))
    Else
        SPK_IniLine$ = SPK_PrKey$(spiI - SPK_PK_N - SPK_FX_N) + "=" + LTrim$(Str$(-(spkProto(spiI - SPK_PK_N - SPK_FX_N) <> 0)))
    End If
End Function

' -1 when slot sidI is a consonant-source switch at its SPK_Init default (knobs and features are never left out)
Function SPK_IniDefault% (sidI As Integer)
    SPK_IniDefault% = 0
    If sidI < SPK_PK_N + SPK_FX_N Then Exit Function
    If spkProto(sidI - SPK_PK_N - SPK_FX_N) = spkPrDef(sidI - SPK_PK_N - SPK_FX_N) Then SPK_IniDefault% = -1
End Function

Function SPK_ProsodySave$ (spsSrc As String)
    Dim spsP As Long, spsQ As Long, spsL As String, spsT As String, spsE As Integer, spsI As Integer
    Dim spsOut As String, spsKey As String, spsCr As String, spsDone(0 To SPK_PK_N + SPK_FX_N + SPK_PR_N + SPK_VOICE_MAX - 1) As Integer
    spsP = 1
    Do While spsP <= Len(spsSrc)
        spsQ = InStr(spsP, spsSrc, Chr$(10))
        If spsQ = 0 Then spsQ = Len(spsSrc) + 1
        spsL = Mid$(spsSrc, spsP, spsQ - spsP)
        spsP = spsQ + 1
        spsCr = ""
        If Right$(spsL, 1) = Chr$(13) Then spsCr = Chr$(13) : spsL = Left$(spsL, Len(spsL) - 1)
        spsT = LTrim$(spsL)
        spsE = InStr(spsT, "=")
        If Left$(spsT, 1) <> ";" And spsE > 1 Then
            spsKey = RTrim$(Left$(spsT, spsE - 1))
            For spsI = 0 To SPK_PK_N + SPK_FX_N + SPK_PR_N + spkVoiceN - 1
                If Left$(SPK_IniLine$(spsI), Len(spsKey) + 1) = spsKey + "=" And spsDone(spsI) = 0 Then
                    spsL = SPK_IniLine$(spsI) : spsDone(spsI) = -1
                    Exit For
                End If
            Next spsI
        End If
        spsOut = spsOut + spsL + spsCr + Chr$(10)
    Loop
    ' a consonant-source switch at its SPK_Init default and not in the file stays out of it
    For spsI = 0 To SPK_PK_N + SPK_FX_N + SPK_PR_N - 1
        If spsDone(spsI) = 0 And SPK_IniDefault%(spsI) = 0 Then spsOut = spsOut + SPK_IniLine$(spsI) + Chr$(10)
    Next spsI
    SPK_ProsodySave$ = spsOut
End Function
