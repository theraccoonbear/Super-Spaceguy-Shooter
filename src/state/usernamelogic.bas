' usernamelogic.bas -- the callsign screen's input, no drawing (username.bas draws it)
'
' r = UN_Input%(s$, cur, maxLen)   once per frame; edits s$ / cur and returns UN_NONE, UN_EDIT,
'                                  UN_DONE or UN_SKIP.
' Keyboard (always): ENTER / SPACE done, ESC skip, any other key goes to TXE_Key%.
' Pad (while INP_LastDevice% is the pad) is an arcade letter spinner: up / down spin the
' character under the cursor through UN_SPIN_SET (wrapping; held, it repeats after
' UN_REP_DELAY frames, then every UN_REP_EVERY, for at most UN_REP_MAX frames; see UN_RepStep%),
' left / right move one character, A = next character, B = delete, Y = cycle its ~X color,
' Start = done, Back = skip. Both edit the same string and cursor, so switching device
' mid-entry carries straight on.
'
' The pad's character under the cursor is the first one at or after cur, ~X tokens skipped;
' none means the empty slot past the end, where up / down / right add a character. Moving
' on from the last character appends an "A".
'   p = UN_SpinAt%(s$, cur)               raw index (1-based) of that character, 0 = empty slot
'   UN_PadSpin s$, cur, dir, maxLen       dir 1 = next in UN_SPIN_SET, -1 = previous
'   UN_PadLeft s$, cur                    onto the previous character
'   UN_PadNext s$, cur, maxLen            onto the next character (appending at the end)
'   UN_PadDel s$, cur                     delete it and step back (the empty slot: backspace)
'   UN_PadColor s$, cur, maxLen           its color to the next ~X code; the rest keep theirs
' Each action also sets uiSfx: a spin its character's tick (deny when there's no room), a
' character added the type click (deny at maxLen), a delete the falling blip, a color
' change the shimmer (deny over maxLen), done confirm (deny under UN_MIN_LEN), skip back.
' First run only (username.bas): done or skip opens a confirm step (UN_ConfOpen, UN_ConfInput%)
' that shows the name to be saved, with OK / EDIT.
' Local variable prefix: ul*

Const UN_NONE = 0
Const UN_EDIT = 1
Const UN_DONE = 2
Const UN_SKIP = 3
Const UN_SPIN_SET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -."
Const UN_REP_DELAY = 18
Const UN_REP_EVERY = 5
Const UN_REP_MAX = 180   ' frames (3 s at 60 fps) one hold may repeat; then it needs a release
Const UN_MIN_LEN = 3
Const UN_BACK = 4        ' UN_ConfInput%: EDIT picked, back to the entry

' The spinner's up / down state: the direction repeating, frames it has been held, last frame's
' levels, and per direction whether it is locked (no repeat until released).
Dim Shared unRepDir As Integer, unRepN As Integer
Dim Shared unRepUpWas As Integer, unRepDnWas As Integer, unRepLockUp As Integer, unRepLockDn As Integer
' The first-run confirm step: shown, OK (0) or EDIT (1) selected, armed once every confirm key is up,
' and the name as it was before done or skip, which EDIT puts back.
Dim Shared unConfirm As Integer, unConfSel As Integer, unConfArm As Integer, unConfPrev As String

' Neutral from now on: a direction down at this moment (screen entry, a confirm or back) neither
' steps nor repeats until it has been released.
Sub UN_RepReset (ulRrUp As Integer, ulRrDn As Integer)
    unRepDir = 0 : unRepN = 0
    unRepUpWas = (ulRrUp <> 0) : unRepDnWas = (ulRrDn <> 0)
    unRepLockUp = unRepUpWas : unRepLockDn = unRepDnWas
End Sub

' One frame of the spinner from this frame's up / down levels: 1 = spin up, -1 = down, 0 = none.
' A press steps once; holding the same direction repeats after UN_REP_DELAY frames, then every
' UN_REP_EVERY, and stops after UN_REP_MAX frames until a release, so a level that never drops
' (a release the pad never reported) can't spin on forever.
Function UN_RepStep% (ulRsUp As Integer, ulRsDn As Integer)
    Dim ulRsU As Integer, ulRsD As Integer
    ulRsU = (ulRsUp <> 0) : ulRsD = (ulRsDn <> 0)
    If ulRsU = 0 Then unRepLockUp = 0
    If ulRsD = 0 Then unRepLockDn = 0
    UN_RepStep% = 0
    If ulRsU And unRepUpWas = 0 Then
        unRepDir = 1 : unRepN = 0 : UN_RepStep% = 1
    ElseIf ulRsD And unRepDnWas = 0 Then
        unRepDir = -1 : unRepN = 0 : UN_RepStep% = -1
    ElseIf (unRepDir > 0 And ulRsU And unRepLockUp = 0) Or (unRepDir < 0 And ulRsD And unRepLockDn = 0) Then
        unRepN = unRepN + 1
        If unRepN >= UN_REP_MAX Then
            If unRepDir > 0 Then unRepLockUp = -1 Else unRepLockDn = -1
            unRepDir = 0
        ElseIf unRepN >= UN_REP_DELAY And (unRepN - UN_REP_DELAY) Mod UN_REP_EVERY = 0 Then
            UN_RepStep% = unRepDir
        End If
    Else
        unRepDir = 0
    End If
    unRepUpWas = ulRsU : unRepDnWas = ulRsD
End Function

' A confirm or back: whatever direction is down stops repeating until it is released.
Sub UN_RepCancel
    UN_RepReset unRepUpWas, unRepDnWas
End Sub

Function UN_SpinAt% (ulAS As String, ulAC As Integer)
    Dim ulAP As Integer
    ulAP = ulAC + 1
    Do While TXE_IsTok%(ulAS, ulAP)
        ulAP = ulAP + 2
    Loop
    If ulAP > Len(ulAS) Then ulAP = 0
    UN_SpinAt% = ulAP
End Function

Sub UN_PadAppend (ulPS As String, ulPC As Integer, ulPCh As String, ulPMax As Integer)
    If Len(ulPS) >= ulPMax Then Exit Sub
    ulPS = ulPS + ulPCh
    ulPC = Len(ulPS) - 1
End Sub

Sub UN_PadSpin (ulSS As String, ulSC As Integer, ulSDir As Integer, ulSMax As Integer)
    Dim ulSP As Integer, ulSI As Integer, ulSN As Integer
    ulSN = Len(UN_SPIN_SET)
    ulSP = UN_SpinAt%(ulSS, ulSC)
    If ulSP = 0 Then
        If ulSDir > 0 Then UN_PadAppend ulSS, ulSC, Left$(UN_SPIN_SET, 1), ulSMax Else UN_PadAppend ulSS, ulSC, Right$(UN_SPIN_SET, 1), ulSMax
        Exit Sub
    End If
    ' a character outside the set (typed on the keyboard) spins in from either end
    ulSI = InStr(UN_SPIN_SET, UCase$(Mid$(ulSS, ulSP, 1)))
    If ulSI = 0 And ulSDir < 0 Then ulSI = ulSN + 1
    ulSI = ((ulSI - 1 + ulSDir) Mod ulSN + ulSN) Mod ulSN + 1
    Mid$(ulSS, ulSP, 1) = Mid$(UN_SPIN_SET, ulSI, 1)
End Sub

Sub UN_PadLeft (ulLS As String, ulLC As Integer)
    Dim ulLP As Integer, ulLX As Integer
    ulLP = UN_SpinAt%(ulLS, ulLC)
    ulLX = ulLC
    Do While ulLX > 0
        ulLX = TXE_Left%(ulLS, ulLX)
        If UN_SpinAt%(ulLS, ulLX) <> ulLP Then ulLC = ulLX : Exit Sub
    Loop
End Sub

Sub UN_PadNext (ulNS As String, ulNC As Integer, ulNMax As Integer)
    Dim ulNP As Integer
    ulNP = UN_SpinAt%(ulNS, ulNC)
    If ulNP > 0 Then
        ulNC = ulNP
        If UN_SpinAt%(ulNS, ulNC) > 0 Then Exit Sub
    End If
    UN_PadAppend ulNS, ulNC, "A", ulNMax
End Sub

Sub UN_PadDel (ulDS As String, ulDC As Integer)
    Dim ulDP As Integer, ulDX As Integer
    ulDP = UN_SpinAt%(ulDS, ulDC)
    If ulDP > 0 Then
        ulDS = Left$(ulDS, ulDP - 1) + Mid$(ulDS, ulDP + 1)
        UN_PadLeft ulDS, ulDC
        Exit Sub
    End If
    ulDX = ulDC
    UN_PadLeft ulDS, ulDX
    ulDP = UN_SpinAt%(ulDS, ulDX)
    If ulDP = 0 Then Exit Sub
    ulDS = Left$(ulDS, ulDP - 1) + Mid$(ulDS, ulDP + 1)
    ulDC = ulDC - 1
End Sub

' A token goes right before the character, and the color in force before goes back on right
' after it when more text follows, so only this character changes.
Sub UN_PadColor (ulCS As String, ulCC As Integer, ulCMax As Integer)
    Dim ulCP As Integer, ulCOld As String, ulCNew As String, ulCPre As Integer, ulCRest As Integer, ulCAdd As Integer
    ulCP = UN_SpinAt%(ulCS, ulCC)
    If ulCP = 0 Then Exit Sub
    ulCOld = TXE_ColorAt$(ulCS, ulCP)
    If ulCOld = "" Then ulCOld = "~F"
    ulCNew = Mid$("0123456789ABCDEF", InStr("0123456789ABCDEF", UCase$(Right$(ulCOld, 1))) Mod 16 + 1, 1)
    ulCPre = 0
    If ulCP >= 3 Then ulCPre = TXE_IsTok%(ulCS, ulCP - 2)
    ulCRest = 0
    If UN_SpinAt%(ulCS, ulCP) > 0 And TXE_IsTok%(ulCS, ulCP + 1) = 0 Then ulCRest = -1
    ulCAdd = 0
    If ulCPre = 0 Then ulCAdd = 2
    If ulCRest Then ulCAdd = ulCAdd + 2
    If Len(ulCS) + ulCAdd > ulCMax Then Exit Sub
    If ulCRest Then ulCS = Left$(ulCS, ulCP) + ulCOld + Mid$(ulCS, ulCP + 1)
    If ulCPre Then
        Mid$(ulCS, ulCP - 1, 1) = ulCNew
    Else
        ulCS = Left$(ulCS, ulCP - 1) + "~" + ulCNew + Mid$(ulCS, ulCP)
    End If
End Sub

Sub UN_DoneSfx (ulDnS As String)
    If Len(ulDnS) = 0 Or Len(ulDnS) >= UN_MIN_LEN Then uiSfx = SND_UI_OK Else uiSfx = SND_UI_DENY
End Sub

' A keyboard edit from ulKS0 to ulKS (cursor ulKC after it).
Sub UN_KeySfx (ulKS0 As String, ulKS As String, ulKC As Integer, ulKKey As Long)
    If ulKKey = TXE_KEY_BKSP Or ulKKey = TXE_KEY_DEL Then
        If Len(ulKS) < Len(ulKS0) Then uiSfx = SND_UI_DEL
    ElseIf ulKKey >= 33 And ulKKey <= 126 Then
        If Len(ulKS) = Len(ulKS0) Then
            uiSfx = SND_UI_DENY
        ElseIf TXE_IsTok%(ulKS, ulKC - 1) Or TXE_IsTok%(ulKS, ulKC) Then
            uiSfx = SND_UI_COLOR
        Else
            uiSfx = SND_UI_TYPE
        End If
    End If
End Sub

' A spin from ulYS0 to ulYS: the tick for the character now under the cursor, or deny when
' the empty slot had no room for one.
Sub UN_SpinSfx (ulYS0 As String, ulYS As String, ulYC As Integer)
    Dim ulYP As Integer, ulYI As Integer
    If ulYS = ulYS0 Then uiSfx = SND_UI_DENY : Exit Sub
    ulYP = UN_SpinAt%(ulYS, ulYC)
    If ulYP = 0 Then Exit Sub
    ulYI = InStr(UN_SPIN_SET, UCase$(Mid$(ulYS, ulYP, 1)))
    If ulYI > 0 Then uiSfx = SND_UI_SPIN + ulYI - 1
End Sub

Function UN_Input% (ulIS As String, ulIC As Integer, ulIMax As Integer)
    Dim ulIKey As Long, ulIS0 As String, ulIC0 As Integer, ulIRep As Integer
    Dim ulIT As String, ulITC As Integer
    UN_Input% = UN_NONE
    ulIKey = KEY_Hit&
    Select Case ulIKey
        Case 0
        Case 13, 32 : UN_RepCancel : UN_DoneSfx ulIS : UN_Input% = UN_DONE : Exit Function
        Case 27 : UN_RepCancel : uiSfx = SND_UI_BACK : UN_Input% = UN_SKIP : Exit Function
        Case Else
            ulIT = ulIS
            If TXE_Key%(ulIS, ulIC, ulIKey, ulIMax) Then UN_Input% = UN_EDIT : UN_KeySfx ulIT, ulIS, ulIC, ulIKey
    End Select
    If INP_LastDevice% <> INP_DEV_PAD Then UN_RepReset held(E3D_KEY_UP), held(E3D_KEY_DOWN) : Exit Function
    If KEY_Pressed%(E3D_KEY_PAD_START) Then UN_RepCancel : UN_DoneSfx ulIS : UN_Input% = UN_DONE : Exit Function
    If KEY_Pressed%(E3D_KEY_PAD_SELECT) Then UN_RepCancel : uiSfx = SND_UI_BACK : UN_Input% = UN_SKIP : Exit Function

    ulIS0 = ulIS : ulIC0 = ulIC
    If ulIC < 0 Then ulIC = 0
    If ulIC > Len(ulIS) Then ulIC = Len(ulIS)
    ulIRep = UN_RepStep%(held(E3D_KEY_UP), held(E3D_KEY_DOWN))
    If ulIRep <> 0 Then
        ulIT = ulIS
        UN_PadSpin ulIS, ulIC, ulIRep, ulIMax : UN_SpinSfx ulIT, ulIS, ulIC
    End If
    If KEY_Pressed%(E3D_KEY_PAD_A) Or KEY_Pressed%(E3D_KEY_PAD_B) Or KEY_Pressed%(E3D_KEY_PAD_Y) Then UN_RepCancel
    If KEY_Pressed%(E3D_KEY_LEFT) Then UN_PadLeft ulIS, ulIC
    If KEY_Pressed%(E3D_KEY_RIGHT) Or KEY_Pressed%(E3D_KEY_PAD_A) Then
        ulIT = ulIS : ulITC = ulIC
        UN_PadNext ulIS, ulIC, ulIMax
        If Len(ulIS) > Len(ulIT) Then
            uiSfx = SND_UI_TYPE
        ElseIf ulIC = ulITC And Len(ulIS) >= ulIMax Then
            uiSfx = SND_UI_DENY
        End If
    End If
    If KEY_Pressed%(E3D_KEY_PAD_B) Then
        ulIT = ulIS
        UN_PadDel ulIS, ulIC
        If Len(ulIS) < Len(ulIT) Then uiSfx = SND_UI_DEL
    End If
    If KEY_Pressed%(E3D_KEY_PAD_Y) Then
        ulIT = ulIS
        UN_PadColor ulIS, ulIC, ulIMax
        If ulIS <> ulIT Then
            uiSfx = SND_UI_COLOR
        ElseIf UN_SpinAt%(ulIS, ulIC) > 0 Then
            uiSfx = SND_UI_DENY
        End If
    End If
    If ulIS <> ulIS0 Or ulIC <> ulIC0 Then UN_Input% = UN_EDIT
End Function

' The first-run confirm step, once per frame while unConfirm: returns UN_DONE (OK picked),
' UN_BACK (EDIT picked) or UN_NONE. Left / right / up / down toggle OK and EDIT; ENTER / SPACE /
' pad A / Start pick the selection, ESC / pad B / Back pick EDIT. Nothing counts until every
' confirm and back key is up (unConfArm), so the press that finished the entry can't pick too.
Sub UN_ConfOpen
    unConfirm = -1 : unConfSel = 0 : unConfArm = 0
End Sub

Function UN_ConfInput%
    Dim ulCfKey As Long, ulCfPick As Integer
    UN_ConfInput% = UN_NONE
    ulCfKey = KEY_Hit&
    If unConfArm = 0 Then
        If held(E3D_KEY_ENTER) = 0 And held(E3D_KEY_SPACE) = 0 And held(E3D_KEY_ESCAPE) = 0 And held(E3D_KEY_PAD_A) = 0 And held(E3D_KEY_PAD_B) = 0 And held(E3D_KEY_PAD_START) = 0 And held(E3D_KEY_PAD_SELECT) = 0 Then
            unConfArm = -1
            Do While KEY_Hit& <> 0 : Loop
        End If
        Exit Function
    End If
    ulCfPick = -1
    Select Case ulCfKey
        Case 13, 32 : ulCfPick = unConfSel
        Case 27 : ulCfPick = 1
    End Select
    If KEY_Pressed%(E3D_KEY_PAD_A) Or KEY_Pressed%(E3D_KEY_PAD_START) Then ulCfPick = unConfSel
    If KEY_Pressed%(E3D_KEY_PAD_B) Or KEY_Pressed%(E3D_KEY_PAD_SELECT) Then ulCfPick = 1
    If ulCfPick = 0 Then unConfirm = 0 : uiSfx = SND_UI_OK : UN_ConfInput% = UN_DONE : Exit Function
    If ulCfPick = 1 Then unConfirm = 0 : uiSfx = SND_UI_BACK : UN_ConfInput% = UN_BACK : Exit Function
    If KEY_Pressed%(E3D_KEY_LEFT) Or KEY_Pressed%(E3D_KEY_RIGHT) Or KEY_Pressed%(E3D_KEY_UP) Or KEY_Pressed%(E3D_KEY_DOWN) Then
        unConfSel = 1 - unConfSel : uiSfx = SND_UI_MOVE
    End If
End Function
