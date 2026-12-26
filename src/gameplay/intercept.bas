' intercept.bas -- when and where something closing on the ship along x crosses the ship's plane,
' and whether it will hit (#433). The slingshot's debris rings, the asteroid rings on every other
' level (state/asteroids.bas) and the enemy-shot rings (state/combat.bas) share it.
' No rendering or game state here, so tests drive it directly:
'   t = ICPT_CrossFrames!(dx, vx)     frames until something dx ahead closing at vx crosses; -1 never
'   k = ICPT_Hits%(ay, az, sy, sz, r) -1 when a crossing at (ay, az) passes within r of (sy, sz)
'   k = ICPT_Touch%(dx, dy, dz, r, hx, hy, hz)
'       -1 when a sphere of radius r, its centre (dx, dy, dz) from a box's centre, touches the box
'       (half-extents hx, hy, hz). The asteroid hit test (#569): ASTEROIDS_Update's collisions and
'       ICPT_Rock's prediction both use it, so a ring and the real hit agree
'   f = ICPT_RingFrac!(t, window)     1 = ring wide open (t >= window), 0 = impact now
'   i = ICPT_Soonest%(key(), n)       index of the smallest key >= 0 in key(1..n) (ties: the lowest
'                                     index), 0 when none; the caller clears it to pick the next
'   ICPT_Step accel, sy, sz, svy, svz, x, vx, ay, az, avy, avz, pull, pullDX
'       one frame, in the order a frame plays in: the ship's velocity eases toward 0 by accel (no
'       further input, as PLAYER_Update) and the ship moves, then the rock moves and, once less
'       than pullDX ahead, is drawn pull of the way toward the ship (0: none). Updates in place
'   ICPT_Ahead n, accel, sy, sz, svy, svz, dx, vx, ay, az, avy, avz, pull, pullDX, oSY, oSZ, oAY, oAZ
'       the ship and a rock n frames on (n ICPT_Steps)
'   ICPT_Rock dx, vx, ay, az, avy, avz, rockR, erratic, sy, sz, svy, svz, accel, pull, pullDX,
'             horizon, shipHX, shipHY, shipHZ, fr, cy, cz, hit, touch
'       one asteroid's crossing within horizon frames (fr -1: none), where, and whether it hits:
'       whether, flown frame by frame until it is past the ship, the rock (a sphere of radius
'       rockR) ever touches the ship's box (half-extents shipHX..) per ICPT_Touch%, and touch: frames
'       until it first does (-1: never), the moment ASTEROIDS_Update registers the hit
'   ICPT_Aim n, accel, sy, sz, svy, svz, ay, az, oVY, oVZ
'       the drift (oVY, oVZ) that brings a rock at (ay, az) to where the ship will be n frames on,
'       with no further input (ICPT_Ahead, no bend): the asteroid field's aimed rocks (#578)
'   p = ICPT_AimPct!(prog)            % of field rocks aimed at the ship at level progress prog (0..1):
'                                     waves.ini ast_aim_pct, from its first value to its second
'   k = ICPT_RankKey!(fr, hit, shown, window)  ring order for ICPT_Soonest%: hits first, then misses
'   ok = ICPT_Load%                   read the asteroid ring tuning (waves.ini icpt_*); 0 + icptLoadErr
'   v = ICPT_Get!(k, st)              key k (ICPT_K_*) for stage st: a stage past the list's end uses
'                                     its last value
' Local variable prefix: icp*

Const ICPT_MAX_ST = 16
Const ICPT_K_ON = 1      ' icpt_on      0 / 1
Const ICPT_K_SECS = 2    ' icpt_secs    horizon, seconds
Const ICPT_K_RFAR = 3    ' icpt_r_far   ring radius when it appears, per unit of rock scale
Const ICPT_K_RNEAR = 4   ' icpt_r_near  ring radius at impact, per unit of rock scale
Const ICPT_K_MAX = 5     ' icpt_max     most rings at once; rocks on course to hit always get one
Const ICPT_K_MISSR = 6   ' icpt_miss_r  a miss gets a ring only crossing within this of the ship
Const ICPT_K_N = 6

Dim Shared icptV(1 To ICPT_K_N, 1 To ICPT_MAX_ST) As Single, icptN(1 To ICPT_K_N) As Integer
Dim Shared icptLoadErr As String
Dim Shared icptAimLo As Single, icptAimHi As Single

Function ICPT_CrossFrames! (icpxDX As Single, icpxVX As Single)
    If icpxDX < 0 Or icpxVX >= 0 Then ICPT_CrossFrames! = -1 : Exit Function
    ICPT_CrossFrames! = icpxDX / -icpxVX
End Function

Function ICPT_Hits% (icphAY As Single, icphAZ As Single, icphSY As Single, icphSZ As Single, icphR As Single)
    ICPT_Hits% = ((icphAY - icphSY) ^ 2 + (icphAZ - icphSZ) ^ 2 <= icphR * icphR)
End Function

' The box's closest point to the sphere's centre, per axis, is within r.
Function ICPT_Touch% (icpoDX As Single, icpoDY As Single, icpoDZ As Single, icpoR As Single, icpoHX As Single, icpoHY As Single, icpoHZ As Single)
    Dim icpoQX As Single, icpoQY As Single, icpoQZ As Single
    icpoQX = Abs(icpoDX) - icpoHX : If icpoQX < 0 Then icpoQX = 0
    icpoQY = Abs(icpoDY) - icpoHY : If icpoQY < 0 Then icpoQY = 0
    icpoQZ = Abs(icpoDZ) - icpoHZ : If icpoQZ < 0 Then icpoQZ = 0
    ICPT_Touch% = (icpoQX * icpoQX + icpoQY * icpoQY + icpoQZ * icpoQZ <= icpoR * icpoR)
End Function

Function ICPT_RingFrac! (icprF As Single, icprW As Single)
    If icprF <= 0 Then
        ICPT_RingFrac! = 0
    ElseIf icprF >= icprW Then
        ICPT_RingFrac! = 1
    Else
        ICPT_RingFrac! = icprF / icprW
    End If
End Function

Function ICPT_Soonest% (icpsKey() As Single, icpsN As Integer)
    Dim icpsI As Integer, icpsBest As Integer
    For icpsI = 1 To icpsN
        If icpsKey(icpsI) >= 0 Then
            If icpsBest = 0 Then
                icpsBest = icpsI
            ElseIf icpsKey(icpsI) < icpsKey(icpsBest) Then
                icpsBest = icpsI
            End If
        End If
    Next icpsI
    ICPT_Soonest% = icpsBest
End Function

' The same arithmetic as PLAYER_Update and ASTEROIDS_Update, so a flown prediction lands where the game does.
Sub ICPT_Step (icpeAcc As Single, icpeSY As Single, icpeSZ As Single, icpeVY As Single, icpeVZ As Single, icpeX As Single, icpeVX As Single, icpeAY As Single, icpeAZ As Single, icpeAVY As Single, icpeAVZ As Single, icpePull As Single, icpePullDX As Single)
    icpeVY = icpeVY + (0 - icpeVY) * icpeAcc : icpeVZ = icpeVZ + (0 - icpeVZ) * icpeAcc
    icpeSY = icpeSY + icpeVY : icpeSZ = icpeSZ + icpeVZ
    icpeX = icpeX + icpeVX
    icpeAY = icpeAY + icpeAVY : icpeAZ = icpeAZ + icpeAVZ
    If icpePull > 0 And icpeX < icpePullDX Then
        icpeAY = icpeAY + (icpeSY - icpeAY) * icpePull
        icpeAZ = icpeAZ + (icpeSZ - icpeAZ) * icpePull
    End If
End Sub

Sub ICPT_Ahead (icpaN As Long, icpaAcc As Single, icpaSY As Single, icpaSZ As Single, icpaSVY As Single, icpaSVZ As Single, icpaDX As Single, icpaVX As Single, icpaAY As Single, icpaAZ As Single, icpaAVY As Single, icpaAVZ As Single, icpaPull As Single, icpaPullDX As Single, icpaOSY As Single, icpaOSZ As Single, icpaOAY As Single, icpaOAZ As Single)
    Dim icpaK As Long, icpaVY As Single, icpaVZ As Single, icpaX As Single
    icpaOSY = icpaSY : icpaOSZ = icpaSZ : icpaVY = icpaSVY : icpaVZ = icpaSVZ
    icpaOAY = icpaAY : icpaOAZ = icpaAZ : icpaX = icpaDX
    For icpaK = 1 To icpaN
        ICPT_Step icpaAcc, icpaOSY, icpaOSZ, icpaVY, icpaVZ, icpaX, icpaVX, icpaOAY, icpaOAZ, icpaAVY, icpaAVZ, icpaPull, icpaPullDX
    Next icpaK
End Sub

' Reads one per-stage list; each value at least icplMin (above it when icplStrict). Returns the count (0 = bad).
Function ICPT_LoadList% (icplKey As String, icplK As Integer, icplMin As Single, icplStrict As Integer)
    Dim icplS As String, icplP As Integer, icplQ As Integer, icplN As Integer, icplX As Single
    ICPT_LoadList% = 0
    icplS = CFG_Get$(cfgWaves, icplKey)
    If Len(icplS) = 0 Then Exit Function
    icplP = 1
    Do
        icplQ = InStr(icplP, icplS, ",")
        If icplQ = 0 Then icplQ = Len(icplS) + 1
        If icplN >= ICPT_MAX_ST Then Exit Function
        icplX = Val(Mid$(icplS, icplP, icplQ - icplP))
        If icplX < icplMin Or (icplStrict And icplX = icplMin) Then Exit Function
        icplN = icplN + 1
        icptV(icplK, icplN) = icplX
        icplP = icplQ + 1
    Loop While icplQ <= Len(icplS)
    ICPT_LoadList% = icplN
End Function

Function ICPT_Load%
    Dim icpdI As Integer
    ICPT_Load% = 0
    icptLoadErr = ""
    icptN(ICPT_K_ON) = ICPT_LoadList%("icpt_on", ICPT_K_ON, 0, 0)
    icptN(ICPT_K_SECS) = ICPT_LoadList%("icpt_secs", ICPT_K_SECS, 0, -1)
    icptN(ICPT_K_RFAR) = ICPT_LoadList%("icpt_r_far", ICPT_K_RFAR, 0, -1)
    icptN(ICPT_K_RNEAR) = ICPT_LoadList%("icpt_r_near", ICPT_K_RNEAR, 0, -1)
    icptN(ICPT_K_MAX) = ICPT_LoadList%("icpt_max", ICPT_K_MAX, 1, 0)
    icptN(ICPT_K_MISSR) = ICPT_LoadList%("icpt_miss_r", ICPT_K_MISSR, 0, 0)
    For icpdI = 1 To ICPT_K_N
        If icptN(icpdI) = 0 Then icptLoadErr = "config/waves.ini icpt_*: one or more values each; icpt_secs, icpt_r_far and icpt_r_near above 0, icpt_max 1 or more, the rest 0 or more" : Exit Function
    Next icpdI
    For icpdI = 1 To icptN(ICPT_K_ON)
        If icptV(ICPT_K_ON, icpdI) <> 0 And icptV(ICPT_K_ON, icpdI) <> 1 Then icptLoadErr = "config/waves.ini icpt_on: 0 (off) or 1 (on) for each stage" : Exit Function
    Next icpdI
    If ICPT_LoadAim% = 0 Then icptLoadErr = "config/waves.ini ast_aim_pct: two values (start, end of the field), each 0 to 100" : Exit Function
    For icpdI = 1 To ICPT_MAX_ST
        If ICPT_Get!(ICPT_K_RFAR, icpdI) < ICPT_Get!(ICPT_K_RNEAR, icpdI) Then icptLoadErr = "config/waves.ini icpt_r_far at least icpt_r_near for each stage" : Exit Function
    Next icpdI
    ICPT_Load% = -1
End Function

Function ICPT_Get! (icpgK As Integer, icpgSt As Integer)
    Dim icpgI As Integer
    If icptN(icpgK) = 0 Then ICPT_Get! = 0 : Exit Function
    icpgI = icpgSt
    If icpgI < 1 Then icpgI = 1
    If icpgI > icptN(icpgK) Then icpgI = icptN(icpgK)
    ICPT_Get! = icptV(icpgK, icpgI)
End Function

' One rock: frames until it crosses (-1: erratic rocks are harmless, or it has passed, is not
' closing, or crosses after horizon frames) and where (cy, cz) per ICPT_Ahead. hit is -1 when,
' flown frame by frame (ICPT_Step) from now until it is past the ship, it touches the ship's box
' (ICPT_Touch%): the test ASTEROIDS_Update makes each frame; touch is the frame it first does.
Sub ICPT_Rock (icpkDX As Single, icpkVX As Single, icpkAY As Single, icpkAZ As Single, icpkAVY As Single, icpkAVZ As Single, icpkRockR As Single, icpkErratic As Integer, icpkSY As Single, icpkSZ As Single, icpkSVY As Single, icpkSVZ As Single, icpkAcc As Single, icpkPull As Single, icpkPullDX As Single, icpkHorizon As Single, icpkHX As Single, icpkHY As Single, icpkHZ As Single, icpkFr As Single, icpkCY As Single, icpkCZ As Single, icpkHit As Integer, icpkTouch As Single)
    Dim icpkK As Long, icpkN As Long, icpkSY2 As Single, icpkSZ2 As Single, icpkVY As Single, icpkVZ As Single
    Dim icpkX As Single, icpkAY2 As Single, icpkAZ2 As Single
    icpkFr = -1 : icpkHit = 0 : icpkTouch = -1 : icpkCY = icpkAY : icpkCZ = icpkAZ
    If icpkErratic Then Exit Sub
    icpkFr = ICPT_CrossFrames!(icpkDX, icpkVX)
    If icpkFr < 0 Or icpkFr > icpkHorizon Then icpkFr = -1 : Exit Sub
    icpkN = CLng(icpkFr)
    icpkSY2 = icpkSY : icpkSZ2 = icpkSZ : icpkVY = icpkSVY : icpkVZ = icpkSVZ
    icpkX = icpkDX : icpkAY2 = icpkAY : icpkAZ2 = icpkAZ
    Do
        icpkK = icpkK + 1
        ICPT_Step icpkAcc, icpkSY2, icpkSZ2, icpkVY, icpkVZ, icpkX, icpkVX, icpkAY2, icpkAZ2, icpkAVY, icpkAVZ, icpkPull, icpkPullDX
        If icpkK = icpkN Then icpkCY = icpkAY2 : icpkCZ = icpkAZ2
        If icpkHit = 0 Then
            icpkHit = ICPT_Touch%(icpkX, icpkAY2 - icpkSY2, icpkAZ2 - icpkSZ2, icpkRockR, icpkHX, icpkHY, icpkHZ)
            If icpkHit Then icpkTouch = icpkK
        End If
    Loop Until icpkK >= icpkN And (icpkHit Or icpkX < -(icpkHX + icpkRockR))
End Sub

' The ring order key for ICPT_Soonest%: hits by frames, then misses ringed (shown) by frames after
' every hit within a window-frame horizon; -1 for no ring.
Function ICPT_RankKey! (icprkFr As Single, icprkHit As Integer, icprkShown As Integer, icprkW As Single)
    ICPT_RankKey! = -1
    If icprkFr < 0 Then Exit Function
    If icprkHit Then
        ICPT_RankKey! = icprkFr
    ElseIf icprkShown Then
        ICPT_RankKey! = icprkFr + icprkW + 1
    End If
End Function

' ast_aim_pct: exactly two values, each 0 to 100, into icptAimLo / icptAimHi. Returns 0 when bad.
Function ICPT_LoadAim%
    Dim icpmS As String, icpmQ As Integer
    ICPT_LoadAim% = 0
    icpmS = CFG_Get$(cfgWaves, "ast_aim_pct")
    icpmQ = InStr(icpmS, ",")
    If icpmQ = 0 Or InStr(icpmQ + 1, icpmS, ",") > 0 Then Exit Function
    icptAimLo = Val(Left$(icpmS, icpmQ - 1)) : icptAimHi = Val(Mid$(icpmS, icpmQ + 1))
    If icptAimLo < 0 Or icptAimLo > 100 Or icptAimHi < 0 Or icptAimHi > 100 Then Exit Function
    ICPT_LoadAim% = -1
End Function

Function ICPT_AimPct! (icpqProg As Single)
    Dim icpqP As Single
    icpqP = icpqProg
    If icpqP < 0 Then icpqP = 0
    If icpqP > 1 Then icpqP = 1
    ICPT_AimPct! = icptAimLo + (icptAimHi - icptAimLo) * icpqP
End Function

Sub ICPT_Aim (icpiN As Long, icpiAcc As Single, icpiSY As Single, icpiSZ As Single, icpiSVY As Single, icpiSVZ As Single, icpiAY As Single, icpiAZ As Single, icpiOVY As Single, icpiOVZ As Single)
    Dim icpiTY As Single, icpiTZ As Single, icpiRY As Single, icpiRZ As Single
    ICPT_Ahead icpiN, icpiAcc, icpiSY, icpiSZ, icpiSVY, icpiSVZ, 0, 0, icpiAY, icpiAZ, 0, 0, 0, 0, icpiTY, icpiTZ, icpiRY, icpiRZ
    icpiOVY = (icpiTY - icpiAY) / icpiN
    icpiOVZ = (icpiTZ - icpiAZ) / icpiN
End Sub
