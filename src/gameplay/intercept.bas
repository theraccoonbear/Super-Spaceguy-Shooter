' intercept.bas -- when and where something closing on the ship along x crosses the ship's plane,
' and whether it will hit (#433). The slingshot's debris rings, the asteroid rings on every other
' level (state/asteroids.bas) and the enemy-shot rings (state/combat.bas) share it.
' No rendering or game state here, so tests drive it directly:
'   t = ICPT_CrossFrames!(dx, vx)     frames until something dx ahead closing at vx crosses; -1 never
'   k = ICPT_Hits%(ay, az, sy, sz, r) -1 when a crossing at (ay, az) passes within r of (sy, sz)
'   f = ICPT_RingFrac!(t, window)     1 = ring wide open (t >= window), 0 = impact now
'   i = ICPT_Soonest%(key(), n)       index of the smallest key >= 0 in key(1..n) (ties: the lowest
'                                     index), 0 when none; the caller clears it to pick the next
'   ICPT_Ahead n, accel, sy, sz, svy, svz, dx, vx, ay, az, avy, avz, pull, pullDX, oSY, oSZ, oAY, oAZ
'       the ship and a rock n frames on, the order a frame plays in: the ship's velocity eases
'       toward 0 by accel (no further input) and the ship moves, then the rock moves and, once
'       less than pullDX ahead, is drawn pull of the way toward the ship (0: none)
'   ICPT_Rock dx, vx, ay, az, avy, avz, scl, erratic, sy, sz, svy, svz, accel, pull, pullDX,
'             horizon, shipR, hitPerScl, fr, cy, cz, hit
'       one asteroid's crossing within horizon frames (fr -1: none), where, and whether it hits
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
Const ICPT_K_HIT = 5     ' icpt_hit     rock hit radius per unit of rock scale
Const ICPT_K_SHIPR = 6   ' icpt_ship_r  the ship's hit radius, added to the rock's
Const ICPT_K_MAX = 7     ' icpt_max     most rings at once
Const ICPT_K_MISSR = 8   ' icpt_miss_r  a miss gets a ring only crossing within this of the ship
Const ICPT_K_N = 8

Dim Shared icptV(1 To ICPT_K_N, 1 To ICPT_MAX_ST) As Single, icptN(1 To ICPT_K_N) As Integer
Dim Shared icptLoadErr As String

Function ICPT_CrossFrames! (icpxDX As Single, icpxVX As Single)
    If icpxDX < 0 Or icpxVX >= 0 Then ICPT_CrossFrames! = -1 : Exit Function
    ICPT_CrossFrames! = icpxDX / -icpxVX
End Function

Function ICPT_Hits% (icphAY As Single, icphAZ As Single, icphSY As Single, icphSZ As Single, icphR As Single)
    ICPT_Hits% = ((icphAY - icphSY) ^ 2 + (icphAZ - icphSZ) ^ 2 <= icphR * icphR)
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

Sub ICPT_Ahead (icpaN As Long, icpaAcc As Single, icpaSY As Single, icpaSZ As Single, icpaSVY As Single, icpaSVZ As Single, icpaDX As Single, icpaVX As Single, icpaAY As Single, icpaAZ As Single, icpaAVY As Single, icpaAVZ As Single, icpaPull As Single, icpaPullDX As Single, icpaOSY As Single, icpaOSZ As Single, icpaOAY As Single, icpaOAZ As Single)
    Dim icpaK As Long, icpaVY As Single, icpaVZ As Single, icpaX As Single
    icpaOSY = icpaSY : icpaOSZ = icpaSZ : icpaVY = icpaSVY : icpaVZ = icpaSVZ
    icpaOAY = icpaAY : icpaOAZ = icpaAZ : icpaX = icpaDX
    For icpaK = 1 To icpaN
        icpaVY = icpaVY * (1 - icpaAcc) : icpaVZ = icpaVZ * (1 - icpaAcc)
        icpaOSY = icpaOSY + icpaVY : icpaOSZ = icpaOSZ + icpaVZ
        icpaX = icpaX + icpaVX
        icpaOAY = icpaOAY + icpaAVY : icpaOAZ = icpaOAZ + icpaAVZ
        If icpaPull > 0 And icpaX < icpaPullDX Then
            icpaOAY = icpaOAY + (icpaOSY - icpaOAY) * icpaPull
            icpaOAZ = icpaOAZ + (icpaOSZ - icpaOAZ) * icpaPull
        End If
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
    icptN(ICPT_K_HIT) = ICPT_LoadList%("icpt_hit", ICPT_K_HIT, 0, -1)
    icptN(ICPT_K_SHIPR) = ICPT_LoadList%("icpt_ship_r", ICPT_K_SHIPR, 0, 0)
    icptN(ICPT_K_MAX) = ICPT_LoadList%("icpt_max", ICPT_K_MAX, 1, 0)
    icptN(ICPT_K_MISSR) = ICPT_LoadList%("icpt_miss_r", ICPT_K_MISSR, 0, 0)
    For icpdI = 1 To ICPT_K_N
        If icptN(icpdI) = 0 Then icptLoadErr = "config/waves.ini icpt_*: one or more values each; icpt_secs, icpt_r_far, icpt_r_near and icpt_hit above 0, icpt_max 1 or more, the rest 0 or more" : Exit Function
    Next icpdI
    For icpdI = 1 To icptN(ICPT_K_ON)
        If icptV(ICPT_K_ON, icpdI) <> 0 And icptV(ICPT_K_ON, icpdI) <> 1 Then icptLoadErr = "config/waves.ini icpt_on: 0 (off) or 1 (on) for each stage" : Exit Function
    Next icpdI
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
' closing, or crosses after horizon frames), where (cy, cz) per ICPT_Ahead, and -1 in hit when that
' is within shipR + hitPerScl x scl of the ship's own place by then.
Sub ICPT_Rock (icpkDX As Single, icpkVX As Single, icpkAY As Single, icpkAZ As Single, icpkAVY As Single, icpkAVZ As Single, icpkScl As Single, icpkErratic As Integer, icpkSY As Single, icpkSZ As Single, icpkSVY As Single, icpkSVZ As Single, icpkAcc As Single, icpkPull As Single, icpkPullDX As Single, icpkHorizon As Single, icpkShipR As Single, icpkHitScl As Single, icpkFr As Single, icpkCY As Single, icpkCZ As Single, icpkHit As Integer)
    Dim icpkOSY As Single, icpkOSZ As Single
    icpkFr = -1 : icpkHit = 0 : icpkCY = icpkAY : icpkCZ = icpkAZ
    If icpkErratic Then Exit Sub
    icpkFr = ICPT_CrossFrames!(icpkDX, icpkVX)
    If icpkFr < 0 Or icpkFr > icpkHorizon Then icpkFr = -1 : Exit Sub
    ICPT_Ahead CLng(icpkFr), icpkAcc, icpkSY, icpkSZ, icpkSVY, icpkSVZ, icpkDX, icpkVX, icpkAY, icpkAZ, icpkAVY, icpkAVZ, icpkPull, icpkPullDX, icpkOSY, icpkOSZ, icpkCY, icpkCZ
    icpkHit = ICPT_Hits%(icpkCY, icpkCZ, icpkOSY, icpkOSZ, icpkShipR + icpkHitScl * icpkScl)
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
