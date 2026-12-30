' sysinfo.bas -- the machine and build facts for telemetry's system_info row (#550).
'
' sss.bas calls SYS_Info$ once at startup, after the screen, audio and controllers are up, and
' hands the text to TELEM_SetSystem; every session_start is then followed by a system_info row
' (README-telemetry.md lists the fields). SYS_InfoOf$ builds the text from plain values, so a test
' can check it without a screen. No hostname, user name, path, locale or device name is read.
'
' Local variable prefix: si*

' "windows", "linux", "macos" or "other", from _OS$ text such as "[LINUX][64BIT]".
Function SYS_OsName$ (siOs As String)
    Dim siU As String : siU = UCase$(siOs)
    If InStr(siU, "WIN") Then
        SYS_OsName$ = "windows"
    ElseIf InStr(siU, "MAC") Then
        SYS_OsName$ = "macos"
    ElseIf InStr(siU, "LINUX") Then
        SYS_OsName$ = "linux"
    Else
        SYS_OsName$ = "other"
    End If
End Function

' "dev" in the tools/dev container (it sets SSS_DEV_CONTAINER=1), "other" in another Podman or
' Docker container, else "none".
Function SYS_Container$
    SYS_Container$ = "none"
    If Environ$("SSS_DEV_CONTAINER") = "1" Then SYS_Container$ = "dev" : Exit Function
    $IF WIN THEN
    $ELSE
        If _FileExists("/run/.containerenv") Or _FileExists("/.dockerenv") Then SYS_Container$ = "other"
    $END IF
End Function

' The button layout of the picked pad, or "none" with no pad.
Function SYS_PadLayout$ (siDev As Integer, siLayout As Integer)
    If siDev <= 0 Then SYS_PadLayout$ = "none" : Exit Function
    Select Case siLayout
        Case E3D_LAYOUT_XPAD : SYS_PadLayout$ = "xpad"
        Case E3D_LAYOUT_BT : SYS_PadLayout$ = "bt"
        Case E3D_LAYOUT_WEB : SYS_PadLayout$ = "web"
        Case Else : SYS_PadLayout$ = "unknown"
    End Select
End Function

' Only letters, digits and . _ - survive, so a value can never break the key=value|... format.
Function SYS_Clean$ (siV As String)
    Dim siI As Long, siC As String, siOut As String
    For siI = 1 To Len(siV)
        siC = Mid$(siV, siI, 1)
        If InStr("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-", siC) Then siOut = siOut + siC
    Next siI
    If Len(siOut) = 0 Then siOut = "unknown"
    SYS_Clean$ = Left$(siOut, 32)
End Function

' The word size of a BUILD_ARCH name (QBooster builds, #555): 32 for x86, armv7, wasm32 and ppc
' (the Wii U's 32-bit PowerPC), 64 for everything else (x86_64, arm64, and names not on the list).
Function SYS_ArchBits$ (siArch As String)
    Select Case LCase$(siArch)
        Case "x86", "armv7", "wasm32", "ppc" : SYS_ArchBits$ = "32"
        Case Else : SYS_ArchBits$ = "64"
    End Select
End Function

' 1 for an ARM BUILD_ARCH name (arm64, armv7, or any other arm* or aarch*), else 0.
Function SYS_ArchArm$ (siArch As String)
    Dim siL As String : siL = LCase$(siArch)
    If Left$(siL, 3) = "arm" Or Left$(siL, 5) = "aarch" Then SYS_ArchArm$ = "1" Else SYS_ArchArm$ = "0"
End Function

Function SYS_N$ (siNum As Long)
    SYS_N$ = LTrim$(Str$(siNum))
End Function

' The system_info text from plain values (siOs is _OS$; siCi the CI environment variable). The
' siB* values are the BUILD_OS, BUILD_ARCH, BUILD_TARGET and BUILD_CC lines of the embedded .env
' (QBooster builds, #555, whose _OS$ says [LINUX][64BIT] on every non-Windows target); each one
' that is set wins over _OS$ or siCc. arch and target are left out when their key is absent, so a
' build without them logs the same text as before.
Function SYS_InfoOf$ (siOs As String, siCont As String, siCi As String, siCommit As String, siCc As String, siNet As Integer, siDeskW As Long, siDeskH As Long, siScrW As Long, siScrH As Long, siSnd As Long, siDevs As Long, siPad As Integer, siLayout As Integer, siBOs As String, siBArch As String, siBTarget As String, siBCc As String)
    Dim siOut As String, siBits As String, siArm As String, siOsOut As String, siArch As String, siCcOut As String, siCiOn As Integer
    If InStr(UCase$(siOs), "32BIT") Then siBits = "32" Else siBits = "64"
    siArm = SYS_N$(-(InStr(UCase$(siOs), "ARM") > 0))
    If Len(siBOs) > 0 Then siOsOut = SYS_Clean$(LCase$(siBOs)) Else siOsOut = SYS_OsName$(siOs)
    If Len(siBArch) > 0 Then
        siArch = SYS_Clean$(LCase$(siBArch))
        siBits = SYS_ArchBits$(siArch) : siArm = SYS_ArchArm$(siArch)
    End If
    siCiOn = (Len(siCi) > 0 And LCase$(siCi) <> "false" And siCi <> "0")
    siOut = "os=" + siOsOut + "|bits=" + siBits + "|arm=" + siArm
    If Len(siArch) > 0 Then siOut = siOut + "|arch=" + siArch
    siOut = siOut + "|container=" + SYS_Clean$(siCont) + "|ci=" + SYS_N$(-siCiOn)
    If Len(siBCc) > 0 Then siCcOut = siBCc Else siCcOut = siCc
    siOut = siOut + "|commit=" + SYS_Clean$(siCommit) + "|cc=" + SYS_Clean$(siCcOut)
    If Len(siBTarget) > 0 Then siOut = siOut + "|target=" + SYS_Clean$(siBTarget)
    siOut = siOut + "|net=" + SYS_N$(-(siNet <> 0))
    siOut = siOut + "|desk=" + SYS_N$(siDeskW) + "x" + SYS_N$(siDeskH) + "|scr=" + SYS_N$(siScrW) + "x" + SYS_N$(siScrH)
    siOut = siOut + "|snd_rate=" + SYS_N$(siSnd) + "|devices=" + SYS_N$(siDevs)
    siOut = siOut + "|pad=" + SYS_N$(-(siPad > 0)) + "|pad_layout=" + SYS_PadLayout$(siPad, siLayout)
    SYS_InfoOf$ = siOut
End Function

' This machine's values; after SCREEN, SND_Init, E3D_CtrlInit and TELEM_LoadCredentials.
Function SYS_Info$
    SYS_Info$ = SYS_InfoOf$(_OS$, SYS_Container$, Environ$("CI"), BUILD_COMMIT$, BUILD_CC$, Len(DB_URL) > 0, _DesktopWidth, _DesktopHeight, _Width(0), _Height(0), _SndRate, _Devices, ctrlDev, ctrlLayout, envBuildOs, envBuildArch, envBuildTarget, envBuildCc)
End Function
