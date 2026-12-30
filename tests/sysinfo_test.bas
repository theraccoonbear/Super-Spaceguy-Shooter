' sysinfo_test.bas -- the system_info text telemetry logs after session_start (#550)
'
' Drives SYS_InfoOf$ (src/sys/sysinfo.bas) with plain values: the OS names from _OS$ text, the
' word size, the CI and container flags, the pad layout, and the cleaning that keeps every value
' to letters, digits and . _ - (no comma for the CSV, no | or = for the key=value format, no path),
' and the BUILD_* keys of the embedded .env (#555) that replace os, bits, arm and cc and add arch
' and target.
'
' Build: ./tools/buildqb tests/sysinfo_test.bas
' Run:   builds/sysinfo_test   (exit 0 = all pass)

$CONSOLE:ONLY
OPTION _EXPLICIT
'$INCLUDE:'../src/sys/failfast.bi'

'$INCLUDE:'../src/sys/rng.bas'
'$INCLUDE:'../src/engine3d.bi'
'$INCLUDE:'../src/sys/dims.bas'

Dim Shared DB_URL As String
Dim Shared envBuildOs As String, envBuildArch As String, envBuildTarget As String, envBuildCc As String
Const BUILD_COMMIT$ = "abc1234"
Const BUILD_CC$ = "qb64pe-4.5.0"
Sub DBG_Print (msg As String) : End Sub

'$INCLUDE:'../src/sys/sysinfo.bas'

Dim Shared tcPass As Integer, tcFail As Integer

Sub TC_Assert (condition As Integer, label As String)
    If condition Then
        Print "PASS  " + label
        tcPass = tcPass + 1
    Else
        Print "FAIL  " + label
        tcFail = tcFail + 1
    End If
End Sub

' The value of key k in a key=value|... text, or "(none)".
Function ST_Val$ (stText As String, stKey As String)
    Dim stP As Long, stE As Long, stT As String
    stT = "|" + stText + "|"
    stP = InStr(stT, "|" + stKey + "=")
    If stP = 0 Then ST_Val$ = "(none)" : Exit Function
    stP = stP + Len(stKey) + 2
    stE = InStr(stP, stT, "|")
    ST_Val$ = Mid$(stT, stP, stE - stP)
End Function

' 0 when every value is non-empty and made of letters, digits and . _ - x only.
Function ST_BadValues% (stText As String)
    Dim stI As Long, stC As String, stInVal As Integer, stLen As Long
    For stI = 1 To Len(stText)
        stC = Mid$(stText, stI, 1)
        If stC = "=" Then
            If stInVal Then ST_BadValues% = -1 : Exit Function
            stInVal = -1 : stLen = 0
        ElseIf stC = "|" Then
            If stInVal = 0 Or stLen = 0 Then ST_BadValues% = -1 : Exit Function
            stInVal = 0
        ElseIf stInVal Then
            If InStr("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-", stC) = 0 Then ST_BadValues% = -1 : Exit Function
            stLen = stLen + 1
        End If
    Next stI
    If stInVal = 0 Or stLen = 0 Then ST_BadValues% = -1
End Function

Print "=== sysinfo_test ==="
Dim stS As String

Print "--- 1. a Linux desktop with a pad ---"
stS = SYS_InfoOf$("[LINUX][64BIT]", "dev", "", BUILD_COMMIT$, BUILD_CC$, 0, 1920, 1080, 320, 240, 48000, 3, 3, E3D_LAYOUT_XPAD, "", "", "", "")
TC_Assert stS = "os=linux|bits=64|arm=0|container=dev|ci=0|commit=abc1234|cc=qb64pe-4.5.0|net=0|desk=1920x1080|scr=320x240|snd_rate=48000|devices=3|pad=1|pad_layout=xpad", "1.01  the whole text (" + stS + ")"
TC_Assert ST_BadValues%(stS) = 0, "1.02  every value non-empty, letters, digits and . _ - only"
TC_Assert Len(stS) < 400, "1.03  well under the Worker's 1024-character data cap, settings included"

Print "--- 2. the OS names and word size ---"
TC_Assert SYS_OsName$("[WINDOWS][64BIT]") = "windows", "2.01  windows"
TC_Assert SYS_OsName$("[MACOSX][64BIT][MAC]") = "macos", "2.02  macos"
TC_Assert SYS_OsName$("[LINUX][64BIT]") = "linux", "2.03  linux"
TC_Assert SYS_OsName$("") = "other", "2.04  anything else: other"
stS = SYS_InfoOf$("[WINDOWS][32BIT]", "none", "true", "abc", "qb64pe-4.5.0", -1, 1366, 768, 320, 240, 44100, 2, 0, E3D_LAYOUT_XPAD, "", "", "", "")
TC_Assert ST_Val$(stS, "os") = "windows" And ST_Val$(stS, "bits") = "32", "2.05  32-bit Windows (" + stS + ")"
TC_Assert ST_Val$(stS, "ci") = "1" And ST_Val$(stS, "net") = "1", "2.06  CI=true and a build with credentials"
TC_Assert ST_Val$(stS, "pad") = "0" And ST_Val$(stS, "pad_layout") = "none", "2.07  no pad: pad=0, layout none"
stS = SYS_InfoOf$("[LINUX][64BIT][ARM]", "other", "false", "abc", "qbooster", 0, 0, 0, 320, 240, 0, 2, 5, E3D_LAYOUT_BT, "", "", "", "")
TC_Assert ST_Val$(stS, "arm") = "1" And ST_Val$(stS, "ci") = "0" And ST_Val$(stS, "container") = "other", "2.08  ARM, CI=false is not CI, another container"
TC_Assert ST_Val$(stS, "cc") = "qbooster" And ST_Val$(stS, "snd_rate") = "0" And ST_Val$(stS, "pad_layout") = "bt", "2.09  another toolchain, no audio device, a Bluetooth pad"
TC_Assert SYS_PadLayout$(2, E3D_LAYOUT_UNKNOWN) = "unknown", "2.10  a pad with no known layout"
TC_Assert SYS_PadLayout$(2, E3D_LAYOUT_WEB) = "web", "2.11  a browser's standard pad"

Print "--- 3. values are cleaned ---"
stS = SYS_InfoOf$("[LINUX][64BIT]", "a|b=c,d/e f", "", "", "qb64pe 4.5,0|x", 0, 1, 1, 1, 1, 1, 1, 0, 0, "", "", "", "")
TC_Assert ST_BadValues%(stS) = 0, "3.01  | = , / and spaces are dropped from values (" + stS + ")"
TC_Assert ST_Val$(stS, "container") = "abcdef" And ST_Val$(stS, "commit") = "unknown" And ST_Val$(stS, "cc") = "qb64pe4.50x", "3.02  what is left, and unknown for an empty value"
TC_Assert Len(SYS_Clean$(String$(80, "a"))) = 32, "3.03  a value is at most 32 characters"
TC_Assert InStr(stS, ",") = 0, "3.04  no comma, so the CSV row stays four columns"

Print "--- 4. the container check ---"
TC_Assert SYS_Container$ = "dev" Or SYS_Container$ = "other" Or SYS_Container$ = "none", "4.01  SYS_Container$ is dev, other or none (" + SYS_Container$ + ")"

Print "--- 5. build keys from the .env (QBooster, #555) ---"
Dim stBase As String
stBase = SYS_InfoOf$("[LINUX][64BIT]", "none", "", "abc1234", "qb64pe-4.5.0", -1, 1920, 1080, 320, 240, 48000, 3, 0, 0, "", "", "", "")
TC_Assert InStr(stBase, "arch=") = 0 And InStr(stBase, "target=") = 0, "5.01  no build keys: no arch or target field (" + stBase + ")"
stS = SYS_InfoOf$("[LINUX][64BIT]", "none", "", "abc1234", "qb64pe-4.5.0", -1, 1920, 1080, 320, 240, 48000, 3, 0, 0, "web", "wasm32", "web-jspi", "qbooster-0123456789ab-dirty")
TC_Assert stS = "os=web|bits=32|arm=0|arch=wasm32|container=none|ci=0|commit=abc1234|cc=qbooster-0123456789ab-dirty|target=web-jspi|net=1|desk=1920x1080|scr=320x240|snd_rate=48000|devices=3|pad=0|pad_layout=none", "5.02  a web build: the whole text (" + stS + ")"
TC_Assert ST_BadValues%(stS) = 0, "5.03  every value still non-empty, letters, digits and . _ - only"
stS = SYS_InfoOf$("[LINUX][64BIT]", "none", "", "abc1234", "qb64pe-4.5.0", -1, 1920, 1080, 320, 240, 48000, 3, 0, 0, "android", "arm64", "sss-apk", "")
TC_Assert ST_Val$(stS, "os") = "android" And ST_Val$(stS, "bits") = "64" And ST_Val$(stS, "arm") = "1" And ST_Val$(stS, "arch") = "arm64", "5.04  Android on arm64: 64-bit ARM (" + stS + ")"
TC_Assert ST_Val$(stS, "cc") = "qb64pe-4.5.0" And ST_Val$(stS, "target") = "sss-apk", "5.05  no BUILD_CC: cc stays the compiled-in toolchain"
stS = SYS_InfoOf$("[WINDOWS][64BIT]", "none", "", "abc1234", "qb64pe-4.5.0", 0, 1, 1, 1, 1, 1, 1, 0, 0, "", "", "sss-windows-x86_64", "")
TC_Assert ST_Val$(stS, "os") = "windows" And ST_Val$(stS, "bits") = "64" And ST_Val$(stS, "arch") = "(none)" And ST_Val$(stS, "target") = "sss-windows-x86_64", "5.06  only BUILD_TARGET: os and bits still from _OS$ (" + stS + ")"
stS = SYS_InfoOf$("[LINUX][64BIT][ARM]", "none", "", "abc1234", "qb64pe-4.5.0", 0, 1, 1, 1, 1, 1, 1, 0, 0, "", "x86_64", "", "")
TC_Assert ST_Val$(stS, "arm") = "0" And ST_Val$(stS, "bits") = "64" And ST_Val$(stS, "os") = "linux", "5.07  BUILD_ARCH wins over _OS$ for bits and arm"
TC_Assert Left$(stBase, Len("os=linux|bits=64|arm=0|container=none|ci=0|commit=abc1234|cc=qb64pe-4.5.0|net=1")) = "os=linux|bits=64|arm=0|container=none|ci=0|commit=abc1234|cc=qb64pe-4.5.0|net=1", "5.08  no build keys: the fields as before"

Print "--- 6. the arch mapping ---"
TC_Assert SYS_ArchBits$("x86") = "32" And SYS_ArchBits$("armv7") = "32" And SYS_ArchBits$("wasm32") = "32" And SYS_ArchBits$("ppc") = "32", "6.01  32-bit: x86, armv7, wasm32, ppc"
TC_Assert SYS_ArchBits$("x86_64") = "64" And SYS_ArchBits$("arm64") = "64" And SYS_ArchBits$("riscv64") = "64", "6.02  64-bit: x86_64, arm64, and a name not on the list"
TC_Assert SYS_ArchBits$("ARMv7") = "32", "6.03  the names are matched without case"
TC_Assert SYS_ArchArm$("arm64") = "1" And SYS_ArchArm$("armv7") = "1" And SYS_ArchArm$("aarch64") = "1", "6.04  ARM: arm64, armv7, aarch64"
TC_Assert SYS_ArchArm$("x86_64") = "0" And SYS_ArchArm$("x86") = "0" And SYS_ArchArm$("ppc") = "0" And SYS_ArchArm$("wasm32") = "0", "6.05  not ARM: x86_64, x86, ppc, wasm32"

Print "--- 7. odd build values are cleaned ---"
stS = SYS_InfoOf$("[LINUX][64BIT]", "none", "", "abc", "qb64pe-4.5.0", 0, 1, 1, 1, 1, 1, 1, 0, 0, "Web OS|x=1", "arm 64,v8", "/home/me/a b|c", String$(60, "z") + ",")
TC_Assert ST_BadValues%(stS) = 0 And InStr(stS, ",") = 0, "7.01  | = , / and spaces are dropped from build values (" + stS + ")"
TC_Assert ST_Val$(stS, "os") = "webosx1" And ST_Val$(stS, "arch") = "arm64v8" And ST_Val$(stS, "arm") = "1", "7.02  os and arch lower-cased and cleaned; the cleaned arch is mapped"
TC_Assert ST_Val$(stS, "target") = "homemeabc" And ST_Val$(stS, "cc") = String$(32, "z"), "7.03  target cleaned, cc cut to 32 characters"
stS = SYS_InfoOf$("[LINUX][64BIT]", "none", "", "abc", "qb64pe-4.5.0", 0, 1, 1, 1, 1, 1, 1, 0, 0, "???", "///", "|||", "===")
TC_Assert ST_Val$(stS, "os") = "unknown" And ST_Val$(stS, "arch") = "unknown" And ST_Val$(stS, "target") = "unknown" And ST_Val$(stS, "cc") = "unknown", "7.04  a value with nothing left is unknown, never empty (" + stS + ")"
TC_Assert ST_BadValues%(stS) = 0, "7.05  and the text stays well-formed"

Print ""
Print "=== " + LTrim$(Str$(tcPass + tcFail)) + " tests: " _
    + LTrim$(Str$(tcPass)) + " passed, " + LTrim$(Str$(tcFail)) + " failed ==="
If tcFail > 0 Then System 1 Else System 0
