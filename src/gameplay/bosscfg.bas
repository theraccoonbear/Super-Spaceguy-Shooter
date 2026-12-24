' bosscfg.bas -- per-boss tuning from assets/config/bosses.ini (#432)
'
' Each boss (bastion, hydra, orbiter: the fight's model= in assets/sequence.txt) has its own
' block of <boss>_<knob>=... keys: hit points, bullet homing, fire periods, bullet speeds and
' fan spread, the special cooldown, the approach, the old hunt and darts, and the new movement
' (station orbit, telegraphed line-up, aimed burst) and the charge. A knob is one value, a pair
' (min,max) or one value per phase (3). Every key must be there and in range, or the load fails
' naming it. No game state here, so tests drive it directly:
'   ok = BCF_Load%(store$)          read every boss's knobs from a CFG_Parse$ store; 0 + bcfLoadErr
'   b = BCF_BossIdx%(model$)        1 bastion (also no or an unknown model), 2 hydra, 3 orbiter
'   v = BCF_Get!(b, knob, k)        knob value k (the phase 1..3 for a per-phase knob; 1 or 2 for a pair)
'   n$ = BCF_KnobName$(knob)        the key suffix of a knob (BCF_* constant)
' Local variable prefix: bcf*

Const BCF_BOSSES = 3
Const BCF_HP = 0, BCF_SEEK = 1, BCF_FIRE_INIT = 2, BCF_FIRE = 3, BCF_SHOT_SPEED = 4
Const BCF_FAN_SPREAD = 5, BCF_SPECIAL_COOL = 6, BCF_SPAWN_DIST = 7, BCF_COMBAT_DIST = 8
Const BCF_APPROACH = 9, BCF_APPROACH_GAIN = 10, BCF_HUNT = 11, BCF_DART_RATE = 12
Const BCF_DART_FRAMES = 13, BCF_DART_Y = 14, BCF_DART_Z = 15, BCF_CHARGE_CD = 16
Const BCF_ORBIT_RY = 17, BCF_ORBIT_RZ = 18, BCF_ORBIT_SPEED = 19, BCF_ORBIT_EASE = 20
Const BCF_ORBIT_STEP = 21, BCF_ANCHOR_FOLLOW = 22, BCF_MAX_OFFSET = 23, BCF_HOP = 24
Const BCF_ALIGN_FRAMES = 25, BCF_ALIGN_EASE = 26, BCF_BURST_EVERY = 27, BCF_BURST_SHOTS = 28
Const BCF_BURST_GAP = 29, BCF_FAN_ALTERNATE = 30, BCF_CHARGE_FROM = 31, BCF_CHARGE_WINDUP = 32
Const BCF_CHARGE_PULL = 33, BCF_CHARGE_SPEED = 34, BCF_CHARGE_REACH = 35, BCF_CHARGE_DMG = 36
Const BCF_CHARGE_RECOVER = 37, BCF_CHARGE_STALL = 38, BCF_HOP_SPEED = 39
Const BCF_KNOBS = 40

Dim Shared bcfV(1 To BCF_BOSSES, 0 To BCF_KNOBS - 1, 1 To 3) As Single
Dim Shared bcfLoadErr As String

Function BCF_BossName$ (bcfbB As Integer)
    Select Case bcfbB
        Case 2 : BCF_BossName$ = "hydra"
        Case 3 : BCF_BossName$ = "orbiter"
        Case Else : BCF_BossName$ = "bastion"
    End Select
End Function

Function BCF_BossIdx% (bcfiName As String)
    Select Case LCase$(bcfiName)
        Case "hydra" : BCF_BossIdx% = 2
        Case "orbiter" : BCF_BossIdx% = 3
        Case Else : BCF_BossIdx% = 1
    End Select
End Function

' Name, value count (1, 2 = min,max, 3 = per phase), range and whole-number flag of each knob.
Sub BCF_Knob (bcfkK As Integer, bcfkName As String, bcfkN As Integer, bcfkMin As Single, bcfkMax As Single, bcfkInt As Integer)
    bcfkN = 3 : bcfkInt = 0
    Select Case bcfkK
        Case BCF_HP : bcfkName = "hp" : bcfkN = 1 : bcfkMin = 3 : bcfkMax = 5000 : bcfkInt = -1
        Case BCF_SEEK : bcfkName = "seek" : bcfkN = 1 : bcfkMin = 0 : bcfkMax = 0.5
        Case BCF_FIRE_INIT : bcfkName = "fire_init" : bcfkN = 1 : bcfkMin = 0.1 : bcfkMax = 10
        Case BCF_FIRE : bcfkName = "fire" : bcfkMin = 0.1 : bcfkMax = 10
        Case BCF_SHOT_SPEED : bcfkName = "shot_speed" : bcfkMin = 0.05 : bcfkMax = 2
        Case BCF_FAN_SPREAD : bcfkName = "fan_spread" : bcfkMin = 0 : bcfkMax = 0.5
        Case BCF_SPECIAL_COOL : bcfkName = "special_cool" : bcfkN = 1 : bcfkMin = 0 : bcfkMax = 3600 : bcfkInt = -1
        Case BCF_SPAWN_DIST : bcfkName = "spawn_dist" : bcfkN = 1 : bcfkMin = 20 : bcfkMax = 200
        Case BCF_COMBAT_DIST : bcfkName = "combat_dist" : bcfkN = 1 : bcfkMin = 5 : bcfkMax = 100
        Case BCF_APPROACH : bcfkName = "approach" : bcfkN = 1 : bcfkMin = 0.001 : bcfkMax = 1
        Case BCF_APPROACH_GAIN : bcfkName = "approach_gain" : bcfkN = 1 : bcfkMin = 0 : bcfkMax = 5
        Case BCF_HUNT : bcfkName = "hunt" : bcfkMin = 0 : bcfkMax = 1
        Case BCF_DART_RATE : bcfkName = "dart_rate" : bcfkMin = 0 : bcfkMax = 1
        Case BCF_DART_FRAMES : bcfkName = "dart_frames" : bcfkMin = 1 : bcfkMax = 600 : bcfkInt = -1
        Case BCF_DART_Y : bcfkName = "dart_y" : bcfkN = 2 : bcfkMin = 0 : bcfkMax = 30
        Case BCF_DART_Z : bcfkName = "dart_z" : bcfkN = 2 : bcfkMin = 0 : bcfkMax = 30
        Case BCF_CHARGE_CD : bcfkName = "charge_cd" : bcfkMin = 1 : bcfkMax = 3600 : bcfkInt = -1
        Case BCF_ORBIT_RY : bcfkName = "orbit_ry" : bcfkMin = 0 : bcfkMax = 20
        Case BCF_ORBIT_RZ : bcfkName = "orbit_rz" : bcfkMin = 0 : bcfkMax = 20
        Case BCF_ORBIT_SPEED : bcfkName = "orbit_speed" : bcfkMin = 0 : bcfkMax = 0.2
        Case BCF_ORBIT_EASE : bcfkName = "orbit_ease" : bcfkMin = 0.001 : bcfkMax = 1
        Case BCF_ORBIT_STEP : bcfkName = "orbit_step" : bcfkN = 1 : bcfkMin = 0.01 : bcfkMax = 5
        Case BCF_ANCHOR_FOLLOW : bcfkName = "anchor_follow" : bcfkMin = 0 : bcfkMax = 1
        Case BCF_MAX_OFFSET : bcfkName = "max_offset" : bcfkN = 1 : bcfkMin = 1 : bcfkMax = 30
        Case BCF_HOP : bcfkName = "hop" : bcfkN = 2 : bcfkMin = 0 : bcfkMax = 360
        Case BCF_HOP_SPEED : bcfkName = "hop_speed" : bcfkMin = 0.001 : bcfkMax = 0.5
        Case BCF_ALIGN_FRAMES : bcfkName = "align_frames" : bcfkMin = 0 : bcfkMax = 300 : bcfkInt = -1
        Case BCF_ALIGN_EASE : bcfkName = "align_ease" : bcfkN = 1 : bcfkMin = 0.001 : bcfkMax = 1
        Case BCF_BURST_EVERY : bcfkName = "burst_every" : bcfkMin = 0 : bcfkMax = 10 : bcfkInt = -1
        Case BCF_BURST_SHOTS : bcfkName = "burst_shots" : bcfkMin = 1 : bcfkMax = 10 : bcfkInt = -1
        Case BCF_BURST_GAP : bcfkName = "burst_gap" : bcfkN = 1 : bcfkMin = 1 : bcfkMax = 120 : bcfkInt = -1
        Case BCF_FAN_ALTERNATE : bcfkName = "fan_alternate" : bcfkMin = 0 : bcfkMax = 1 : bcfkInt = -1
        Case BCF_CHARGE_FROM : bcfkName = "charge_from" : bcfkN = 1 : bcfkMin = 1 : bcfkMax = 4 : bcfkInt = -1
        Case BCF_CHARGE_WINDUP : bcfkName = "charge_windup" : bcfkMin = 1 : bcfkMax = 600 : bcfkInt = -1
        Case BCF_CHARGE_PULL : bcfkName = "charge_pull" : bcfkN = 1 : bcfkMin = 0 : bcfkMax = 20
        Case BCF_CHARGE_SPEED : bcfkName = "charge_speed" : bcfkMin = 0.05 : bcfkMax = 5
        Case BCF_CHARGE_REACH : bcfkName = "charge_reach" : bcfkN = 1 : bcfkMin = 0 : bcfkMax = 20
        Case BCF_CHARGE_DMG : bcfkName = "charge_dmg" : bcfkN = 1 : bcfkMin = 0 : bcfkMax = 500 : bcfkInt = -1
        Case BCF_CHARGE_RECOVER : bcfkName = "charge_recover" : bcfkMin = 0 : bcfkMax = 600 : bcfkInt = -1
        Case BCF_CHARGE_STALL : bcfkName = "charge_stall" : bcfkN = 1 : bcfkMin = 2 : bcfkMax = 100
    End Select
End Sub

Function BCF_KnobName$ (bcfnK As Integer)
    Dim bcfnName As String, bcfnN As Integer, bcfnMin As Single, bcfnMax As Single, bcfnInt As Integer
    BCF_Knob bcfnK, bcfnName, bcfnN, bcfnMin, bcfnMax, bcfnInt
    BCF_KnobName$ = bcfnName
End Function

Function BCF_Load% (bcflStore As String)
    Dim bcflB As Integer, bcflK As Integer, bcflI As Integer, bcflKey As String, bcflTxt As String
    Dim bcflName As String, bcflN As Integer, bcflMin As Single, bcflMax As Single, bcflInt As Integer
    Dim bcflPart(1 To 4) As String, bcflCnt As Integer, bcflX As Single
    Dim bcflNew(1 To BCF_BOSSES, 0 To BCF_KNOBS - 1, 1 To 3) As Single
    BCF_Load% = 0
    bcfLoadErr = ""
    For bcflB = 1 To BCF_BOSSES
        For bcflK = 0 To BCF_KNOBS - 1
            BCF_Knob bcflK, bcflName, bcflN, bcflMin, bcflMax, bcflInt
            bcflKey = BCF_BossName$(bcflB) + "_" + bcflName
            bcflTxt = CFG_Get$(bcflStore, bcflKey)
            If Len(bcflTxt) = 0 Then bcfLoadErr = "config/bosses.ini has no " + bcflKey : Exit Function
            UPG_Split bcflTxt, ",", bcflPart(), bcflCnt
            If bcflCnt <> bcflN Then
                bcfLoadErr = "config/bosses.ini " + bcflKey + " needs" + Str$(bcflN) + " value(s), got" + Str$(bcflCnt)
                Exit Function
            End If
            For bcflI = 1 To 3
                If bcflI <= bcflN Then
                    bcflX = Val(bcflPart(bcflI))
                    If bcflX < bcflMin Or bcflX > bcflMax Then
                        bcfLoadErr = "config/bosses.ini " + bcflKey + ":" + Str$(bcflMin) + " to" + Str$(bcflMax)
                        Exit Function
                    End If
                    If bcflInt And bcflX <> Int(bcflX) Then bcfLoadErr = "config/bosses.ini " + bcflKey + " takes whole numbers" : Exit Function
                End If
                ' a single value stands for every phase
                If bcflN = 1 Then
                    bcflNew(bcflB, bcflK, bcflI) = Val(bcflPart(1))
                ElseIf bcflI <= bcflN Then
                    bcflNew(bcflB, bcflK, bcflI) = Val(bcflPart(bcflI))
                End If
            Next bcflI
            If bcflN = 2 And bcflNew(bcflB, bcflK, 1) > bcflNew(bcflB, bcflK, 2) Then
                bcfLoadErr = "config/bosses.ini " + bcflKey + ": min above max" : Exit Function
            End If
        Next bcflK
        If bcflNew(bcflB, BCF_CHARGE_REACH, 1) >= bcflNew(bcflB, BCF_CHARGE_STALL, 1) Or bcflNew(bcflB, BCF_CHARGE_STALL, 1) > bcflNew(bcflB, BCF_COMBAT_DIST, 1) Then
            bcfLoadErr = "config/bosses.ini " + BCF_BossName$(bcflB) + ": charge_reach below charge_stall, charge_stall at most combat_dist" : Exit Function
        End If
        If bcflNew(bcflB, BCF_COMBAT_DIST, 1) >= bcflNew(bcflB, BCF_SPAWN_DIST, 1) Then
            bcfLoadErr = "config/bosses.ini " + BCF_BossName$(bcflB) + ": combat_dist below spawn_dist" : Exit Function
        End If
    Next bcflB
    For bcflB = 1 To BCF_BOSSES
        For bcflK = 0 To BCF_KNOBS - 1
            For bcflI = 1 To 3 : bcfV(bcflB, bcflK, bcflI) = bcflNew(bcflB, bcflK, bcflI) : Next bcflI
        Next bcflK
    Next bcflB
    BCF_Load% = -1
End Function

Function BCF_Get! (bcfgB As Integer, bcfgK As Integer, bcfgI As Integer)
    Dim bcfgP As Integer
    bcfgP = bcfgI
    If bcfgP < 1 Then bcfgP = 1
    If bcfgP > 3 Then bcfgP = 3
    If bcfgB < 1 Or bcfgB > BCF_BOSSES Then bcfgB = 1
    BCF_Get! = bcfV(bcfgB, bcfgK, bcfgP)
End Function
