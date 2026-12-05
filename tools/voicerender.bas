' voicerender.bas -- render lines of text to WAV with the game's speech synth, for the offline
' voice critic (tools/voicecritic, #440). Console only, deterministic (TUNE_Render reseeds the RNG).
'
' Each non-blank line of the input file (a line starting with # is a comment) is spoken with the
' shipped assets/config/speech.ini settings at the NORMAL narration preset and written to
' <outdir>/line_NN.wav (16-bit mono PCM at SAMPLE_RATE). <outdir>/manifest.tsv lists, per line:
' the WAV name, the text, and the ARPAbet phonemes the synth queued for it (vowels with their
' stress digit, pauses left out), read back from the phoneme queue SPK_Say built.
' Every word must be in assets/speech_dict.txt: a word the synth would spell out letter by
' letter fails the run.
'
' Build: tools/dev shell ./tools/buildqb tools/voicerender.bas
' Run:   tools/dev shell builds/voicerender <lines.txt> <outdir>
Option _Explicit
$CONSOLE:ONLY
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/sys/audiorate.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

$EMBED:'assets/speech_dict.txt':'SPEECHDICT'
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

Dim vrArgs As String, vrIn As String, vrDir As String, vrP As Integer
Dim vrF As Integer, vrM As Integer, vrLine As String, vrN As Integer, vrName As String, vrPh As String
vrArgs = LTrim$(RTrim$(Command$))
vrP = InStr(vrArgs, " ")
If vrP = 0 Then Print "usage: voicerender <lines.txt> <outdir>" : System 1
vrIn = Left$(vrArgs, vrP - 1) : vrDir = LTrim$(Mid$(vrArgs, vrP + 1))
If Left$(vrIn, 1) <> "/" Then vrIn = _StartDir$ + "/" + vrIn
If Left$(vrDir, 1) <> "/" Then vrDir = _StartDir$ + "/" + vrDir
If Right$(vrDir, 1) = "/" Then vrDir = Left$(vrDir, Len(vrDir) - 1)
If _FileExists(vrIn) = 0 Then Print "voicerender: no file " + vrIn : System 1
VR_MkDirs vrDir

SPK_Init
If SPK_ProsodyLoad%(_EMBEDDED$("CFGSPEECH")) = 0 Then Print "voicerender: speech.ini: " + spkCfgErr : System 1

vrF = FreeFile
Open vrIn For Input As #vrF
vrM = FreeFile
Open vrDir + "/manifest.tsv" For Output As #vrM
Print #vrM, "wav" + Chr$(9) + "text" + Chr$(9) + "phonemes"
Do While Not EOF(vrF)
    Line Input #vrF, vrLine
    vrLine = LTrim$(RTrim$(vrLine))
    If Len(vrLine) > 0 And Left$(vrLine, 1) <> "#" Then
        vrN = vrN + 1
        TUNE_Render vrLine, VR_PRESET
        If tnCut Then Print "voicerender: line" + Str$(vrN) + " is longer than the render buffer" : System 1
        VR_CheckSpelled vrN
        vrName = "line_" + Right$("0" + LTrim$(Str$(vrN)), 2) + ".wav"
        vrPh = VR_Phonemes$
        VR_WriteWav vrDir + "/" + vrName
        Print #vrM, vrName + Chr$(9) + vrLine + Chr$(9) + vrPh
        Print vrName + Str$(tnLen) + " samples  " + vrPh
    End If
Loop
Close #vrF
Close #vrM
If vrN = 0 Then Print "voicerender: no lines in " + vrIn : System 1
Print "voicerender:" + Str$(vrN) + " lines at" + Str$(SAMPLE_RATE) + " Hz -> " + vrDir
System 0

' The queued phonemes as ARPAbet tokens, pauses left out, vowels with their stress digit.
Function VR_Phonemes$ ()
    Dim vpI As Integer, vpOut As String
    For vpI = 0 To spkPhoneCount - 1
        If spkPhones(vpI) <> SPK_SIL Then
            If Len(vpOut) > 0 Then vpOut = vpOut + " "
            vpOut = vpOut + VR_PhName$(spkPhones(vpI))
            If spkPhones(vpI) <= SPK_UW Then vpOut = vpOut + LTrim$(Str$(spkStress(vpI)))
        End If
    Next vpI
    VR_Phonemes$ = vpOut
End Function

' The SPK_NAMES token for a phoneme ID.
Function VR_PhName$ (vnId As Integer)
    Dim vnP As Integer, vnQ As Integer, vnK As Integer
    vnP = 1
    For vnK = 1 To vnId
        vnP = InStr(vnP, SPK_NAMES, " ") + 1
    Next vnK
    vnQ = InStr(vnP, SPK_NAMES, " ")
    If vnQ = 0 Then vnQ = Len(SPK_NAMES) + 1
    VR_PhName$ = Mid$(SPK_NAMES, vnP, vnQ - vnP)
End Function

' A spelled-out word (not in the dictionary) has a pause after each letter, inside the word's
' own phoneme range; a looked-up word has one only at its end.
Sub VR_CheckSpelled (vcLine As Integer)
    Dim vcW As Integer, vcI As Integer
    For vcW = 0 To spkWordCount - 1
        For vcI = spkWordStart(vcW) To spkWordEnd(vcW) - 1
            If spkPhones(vcI) = SPK_SIL Then
                Print "voicerender: line" + Str$(vcLine) + ": " + spkWordText$(vcW) + " is not in assets/speech_dict.txt (it would be spelled out)"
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
