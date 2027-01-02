' voicerender.bas -- render lines of text to WAV with the game's speech synth, for the offline
' voice critic (tools/voicecritic, #440). Console only, deterministic (TUNE_Render reseeds the RNG).
'
' Usage: voicerender [--formants <ini>] [--prosody <ini>] [--voice <id>] [--timings] <lines.txt> <outdir>
'   --formants <ini>  a speech_formants.ini laid over the shipped tables (SPK_FormantsLoadFile%)
'   --prosody <ini>   a speech.ini read in place of the shipped one (SPK_ProsodyLoad%)
'   --voice <id>      the voice of lines that name none (a voice.<id> of speech.ini; the default voice otherwise, #623)
'   --timings         a fifth manifest column, timings: "start:end" in samples for each phoneme of the
'                     phonemes column (pauses left out, so a gap between two phonemes is a pause; #447)
'
' Each non-blank line of the input file (a line starting with # is a comment) is spoken at the
' NORMAL narration preset and written to <outdir>/<id>.wav (16-bit mono PCM at SAMPLE_RATE). A line
' is "<id><TAB><utterance>[<TAB><say>]" or just "<utterance>" (its id is then line_NN, NN counting lines
' from 01); <say> is the text a reference voice reads for a phoneme line.
' The utterance is text for SPK_Say, or, starting with /, ARPAbet for SPK_SayPhones
' ("/B IH1 T | B EH1 T": | between words, vowels with a stress digit, , ; : . ! ? as breaks).
' Before either, "@<id> " gives the line that voice ("@stan /M EH1 T"); the manifest leaves it out.
' <outdir>/manifest.tsv lists, per line: the WAV name, the utterance, and the ARPAbet phonemes the
' synth queued for it (vowels with their stress digit, pauses left out), read back from the queue,
' and <say> (empty when the line has none).
' A text word missing from assets/speech_dict.txt (it would be spelled out letter by letter) or a
' token that is not a phoneme fails the run.
'
' Build: tools/dev shell ./tools/buildqb tools/voicerender.bas
' Run:   tools/dev shell builds/voicerender [options] <lines.txt> <outdir>
Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
$EMBED:'assets/config/speech_formants.ini':'SPKFORMANTS'
$EMBED:'assets/gametext.txt':'GAMETEXT'
$EMBED:'assets/gamevalues.ini':'GAMEVALUES'
$EMBED:'assets/config/speech.ini':'CFGSPEECH'

Sub DBG_Print (vrDbgMsg As String) : End Sub

'$INCLUDE:'../src/sys/config.bas'
'$INCLUDE:'../src/audio/speech.bas'
'$INCLUDE:'../src/audio/speechcfg.bas'
'$INCLUDE:'../src/sys/gametext.bas'
'$INCLUDE:'../src/2d/crawllayout.bas'
'$INCLUDE:'../src/audio/speechrender.bas'

Const VR_PRESET = 2   ' NORMAL narration speed

Dim vrArgs As String, vrIn As String, vrDir As String, vrP As Integer, vrTok As String, vrPos As Integer
Dim vrFm As String, vrPr As String, vrId As String, vrUtt As String, vrT As Integer, vrSay As String
Dim vrTim As Integer
Dim vrF As Integer, vrM As Integer, vrLine As String, vrN As Integer, vrName As String, vrPh As String
vrArgs = LTrim$(RTrim$(Command$))
Do While Len(vrArgs) > 0
    vrP = InStr(vrArgs, " ")
    If vrP = 0 Then vrTok = vrArgs : vrArgs = "" Else vrTok = Left$(vrArgs, vrP - 1) : vrArgs = LTrim$(Mid$(vrArgs, vrP + 1))
    If vrTok = "--timings" Then
        vrTim = -1
    ElseIf vrTok = "--formants" Or vrTok = "--prosody" Or vrTok = "--voice" Then
        vrP = InStr(vrArgs, " ")
        If vrP = 0 Then Print "voicerender: " + vrTok + " needs a value" : System 1
        If vrTok = "--voice" Then
            tnVoice = Left$(vrArgs, vrP - 1)
        ElseIf vrTok = "--formants" Then
            vrFm = VR_Abs$(Left$(vrArgs, vrP - 1))
        Else
            vrPr = VR_Abs$(Left$(vrArgs, vrP - 1))
        End If
        vrArgs = LTrim$(Mid$(vrArgs, vrP + 1))
    ElseIf vrPos = 0 Then
        vrIn = VR_Abs$(vrTok) : vrPos = 1
    ElseIf vrPos = 1 Then
        vrDir = VR_Abs$(vrTok) : vrPos = 2
    Else
        vrPos = 3
    End If
Loop
If vrPos <> 2 Then Print "usage: voicerender [--formants <ini>] [--prosody <ini>] [--voice <id>] [--timings] <lines.txt> <outdir>" : System 1
If Right$(vrDir, 1) = "/" Then vrDir = Left$(vrDir, Len(vrDir) - 1)
If _FileExists(vrIn) = 0 Then Print "voicerender: no file " + vrIn : System 1
VR_MkDirs vrDir

SPK_Init
If spkFmErr <> "" Then Print "voicerender: " + spkFmErr : System 1
If Len(vrPr) > 0 Then
    If _FileExists(vrPr) = 0 Then Print "voicerender: no file " + vrPr : System 1
    If SPK_ProsodyLoad%(_ReadFile$(vrPr)) = 0 Then Print "voicerender: " + vrPr + ": " + spkCfgErr : System 1
Else
    If SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH")) = 0 Then Print "voicerender: speech.ini: " + spkCfgErr : System 1
End If
If Len(vrFm) > 0 Then
    If SPK_FormantsLoadFile%(vrFm) = 0 Then Print "voicerender: " + vrFm + ": " + spkFmErr : System 1
End If

vrF = FreeFile
Open vrIn For Input As #vrF
vrM = FreeFile
Open vrDir + "/manifest.tsv" For Output As #vrM
If vrTim Then
    Print #vrM, "wav" + Chr$(9) + "text" + Chr$(9) + "phonemes" + Chr$(9) + "say" + Chr$(9) + "timings"
Else
    Print #vrM, "wav" + Chr$(9) + "text" + Chr$(9) + "phonemes" + Chr$(9) + "say"
End If
Do While Not EOF(vrF)
    Line Input #vrF, vrLine
    vrLine = LTrim$(RTrim$(vrLine))
    If Len(vrLine) > 0 And Left$(vrLine, 1) <> "#" Then
        vrN = vrN + 1
        vrT = InStr(vrLine, Chr$(9))
        If vrT > 0 Then
            vrId = RTrim$(Left$(vrLine, vrT - 1)) : vrUtt = LTrim$(Mid$(vrLine, vrT + 1))
        Else
            vrId = "line_" + Right$("0" + LTrim$(Str$(vrN)), 2) : vrUtt = vrLine
        End If
        vrSay = ""
        vrT = InStr(vrUtt, Chr$(9))
        If vrT > 0 Then vrSay = LTrim$(Mid$(vrUtt, vrT + 1)) : vrUtt = RTrim$(Left$(vrUtt, vrT - 1))
        If Len(TUNE_Voice$(vrUtt)) > 0 And SPK_VoiceIdx%(TUNE_Voice$(vrUtt)) < 0 Then Print "voicerender: " + vrId + ": no voice." + TUNE_Voice$(vrUtt) + " in speech.ini" : System 1
        TUNE_Render vrUtt, VR_PRESET
        vrUtt = TUNE_Body$(vrUtt)
        If tnCut Then Print "voicerender: " + vrId + " is longer than the render buffer" : System 1
        If Left$(vrUtt, 1) = "/" Then
            If spkPhErr <> "" Then Print "voicerender: " + vrId + ": " + spkPhErr + " is not a phoneme" : System 1
        Else
            VR_CheckSpelled vrId
        End If
        vrName = vrId + ".wav"
        vrPh = VR_Phonemes$
        VR_WriteWav vrDir + "/" + vrName
        If vrTim Then
            Print #vrM, vrName + Chr$(9) + vrUtt + Chr$(9) + vrPh + Chr$(9) + vrSay + Chr$(9) + VR_Timings$
        Else
            Print #vrM, vrName + Chr$(9) + vrUtt + Chr$(9) + vrPh + Chr$(9) + vrSay
        End If
        Print vrName + Str$(tnLen) + " samples  " + vrPh
    End If
Loop
Close #vrF
Close #vrM
If vrN = 0 Then Print "voicerender: no lines in " + vrIn : System 1
Print "voicerender:" + Str$(vrN) + " lines at" + Str$(SAMPLE_RATE) + " Hz -> " + vrDir
System 0

' A path from the command line, relative to the directory voicerender was started in.
Function VR_Abs$ (vaP As String)
    If Left$(vaP, 1) = "/" Then VR_Abs$ = vaP Else VR_Abs$ = _StartDir$ + "/" + vaP
End Function

' The queued phonemes as ARPAbet tokens, pauses left out, vowels with their stress digit.
Function VR_Phonemes$ ()
    Dim vpI As Integer, vpOut As String
    For vpI = 0 To spkPhoneCount - 1
        If spkPhones(vpI) <> SPK_SIL Then
            If Len(vpOut) > 0 Then vpOut = vpOut + " "
            vpOut = vpOut + SPK_PhName$(spkPhones(vpI))
            If spkPhones(vpI) <= SPK_UW Then vpOut = vpOut + LTrim$(Str$(spkStress(vpI)))
        End If
    Next vpI
    VR_Phonemes$ = vpOut
End Function

' A spelled-out word (not in the dictionary) has a pause after each letter, inside the word's
' own phoneme range; a looked-up word has one only at its end.
Sub VR_CheckSpelled (vcId As String)
    Dim vcW As Integer, vcI As Integer
    For vcW = 0 To spkWordCount - 1
        For vcI = spkWordStart(vcW) To spkWordEnd(vcW) - 1
            If spkPhones(vcI) = SPK_SIL Then
                Print "voicerender: " + vcId + ": " + spkWordText$(vcW) + " is not in assets/speech_dict.txt (it would be spelled out)"
                System 1
            End If
        Next vcI
    Next vcW
End Sub

Sub VR_WriteWav (vwPath As String)
    Dim vwF As Integer, vwI As Long, vwV As Long, vwBuf As String
    If _FileExists(vwPath) Then Kill vwPath
    vwF = FreeFile
    Open vwPath For Binary As #vwF
    vwBuf = "RIFF" + MKL$(36 + tnLen * 2) + "WAVE" + "fmt " + MKL$(16) + MKI$(1) + MKI$(1) + MKL$(SAMPLE_RATE) + MKL$(SAMPLE_RATE * 2) + MKI$(2) + MKI$(16) + "data" + MKL$(tnLen * 2)
    Put #vwF, , vwBuf : vwBuf = ""
    For vwI = 0 To tnLen - 1
        vwV = CLng(tnBuf(vwI) * 32767)
        If vwV > 32767 Then vwV = 32767
        If vwV < -32767 Then vwV = -32767
        vwBuf = vwBuf + MKI$(vwV)
        If Len(vwBuf) >= 8192 Then Put #vwF, , vwBuf : vwBuf = ""
    Next vwI
    If Len(vwBuf) > 0 Then Put #vwF, , vwBuf
    Close #vwF
End Sub

' MkDir for each missing directory along an absolute path.
Sub VR_MkDirs (vmPath As String)
    Dim vmP As Integer
    vmP = 1
    Do
        vmP = InStr(vmP + 1, vmPath + "/", "/")
        If vmP = 0 Then Exit Do
        If _DirExists(Left$(vmPath, vmP - 1)) = 0 Then MkDir Left$(vmPath, vmP - 1)
    Loop While vmP < Len(vmPath)
End Sub

' Each queued phoneme's samples as "start:end" (end exclusive), pauses left out, in the order of
' VR_Phonemes$. The offsets add up SPK_PhoneDur& the way TUNE_Render does, so they are the samples
' SPK_AdvanceOne spent on each phoneme.
Function VR_Timings$ ()
    Dim vtI As Integer, vtAt As Long, vtD As Long, vtOut As String
    For vtI = 0 To spkPhoneCount - 1
        vtD = SPK_PhoneDur&(spkPhones(vtI), spkStress(vtI))
        If spkPhones(vtI) <> SPK_SIL Then
            If Len(vtOut) > 0 Then vtOut = vtOut + " "
            vtOut = vtOut + LTrim$(Str$(vtAt)) + ":" + LTrim$(Str$(vtAt + vtD))
        End If
        vtAt = vtAt + vtD
    Next vtI
    VR_Timings$ = vtOut
End Function
