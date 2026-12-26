' AST_PULL / AST_PULL_X: the combat-level bend toward the ship, for ASTEROIDS_Update and the intercept
' prediction (ASTEROIDS_Intercept) alike.
Const AST_PULL = 0.004
Const AST_PULL_X = 25

Sub ASTEROIDS_Update()
    Dim astUI As Integer, astUJ As Integer, astUHit As Integer, astUNmPts As Long, astUR As Single

    If astNmSndCool > 0 Then astNmSndCool = astNmSndCool - 1
    For astUI = 1 To MAX_ASTEROIDS
        If asteroids(astUI).active Then
            asteroids(astUI).px  = asteroids(astUI).px  + asteroids(astUI).vx
            asteroids(astUI).py  = asteroids(astUI).py  + asteroids(astUI).vy
            asteroids(astUI).pz  = asteroids(astUI).pz  + asteroids(astUI).vz
            asteroids(astUI).rx  = asteroids(astUI).rx  + asteroids(astUI).drx
            asteroids(astUI).ry  = asteroids(astUI).ry  + asteroids(astUI).dry
            asteroids(astUI).rz  = asteroids(astUI).rz  + asteroids(astUI).drz
            If levelType = LEVEL_COMBAT And asteroids(astUI).px < player.px + AST_PULL_X Then
                asteroids(astUI).py = asteroids(astUI).py + (player.py - asteroids(astUI).py) * AST_PULL
                asteroids(astUI).pz = asteroids(astUI).pz + (player.pz - asteroids(astUI).pz) * AST_PULL
            End If
            If asteroids(astUI).px < player.px - 20 Then asteroids(astUI).active = 0
            If asteroids(astUI).life > 0 Then
                asteroids(astUI).life = asteroids(astUI).life - 1
                If asteroids(astUI).life <= 0 Then asteroids(astUI).active = 0
            End If

            astUR = ASTEROIDS_HitR!(astUI)
            For astUJ = 1 To MAX_BULLETS
                If bullets(astUJ).active Then
                    astUHit = ICPT_Touch%(asteroids(astUI).px - bullets(astUJ).px, asteroids(astUI).py - bullets(astUJ).py, asteroids(astUI).pz - bullets(astUJ).pz, astUR, boxLib(MESH_BULLET).hx, boxLib(MESH_BULLET).hy, boxLib(MESH_BULLET).hz)
                    If astUHit Then
                        bullets(astUJ).active = 0
                        SND_Boom
                    End If
                End If
            Next astUJ

            astUHit = ICPT_Touch%(asteroids(astUI).px - player.px, asteroids(astUI).py - player.py, asteroids(astUI).pz - player.pz, astUR, boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz)
            If astUHit And invTimer = 0 Then
                If asteroids(astUI).strafeCool >= 10 Then
                    fxShakeTimer = 6
                    SND_Whoosh asteroids(astUI).scl
                Else
                    SND_Boom
                    XP_Spawn xpIdAsteroid, asteroids(astUI).px, asteroids(astUI).py, asteroids(astUI).pz, asteroids(astUI).vx, asteroids(astUI).vy, asteroids(astUI).vz, 1
                    telemDeathCause = "asteroid"
                    PLAYER_TakeHit DMG_ASTEROID, SHAKE_COLLISION, FLASH_COLLISION
                End If
            ElseIf astNmSndCool = 0 And levelType = LEVEL_ASTEROID Then
                If Abs(asteroids(astUI).py - player.py) < 7 And Abs(asteroids(astUI).pz - player.pz) < 7 Then
                    If asteroids(astUI).px < player.px + 5 And asteroids(astUI).px > player.px - 4 Then
                        fxShakeTimer = 3
                        astNmSndCool = 50
                        SND_Whoosh asteroids(astUI).scl
                        astUNmPts = INT(asteroids(astUI).scl * 60)
                        score = score + astUNmPts
                        CR_Add crAstNear
                        scorePopVal = astUNmPts
                        scorePopTimer = 30
                        scorePopY = scrH * 0.4
                    End If
                End If
            End If
        End If
    Next astUI
End Sub

Sub ASTEROIDS_Draw()
    Dim astDJ As Integer
    Dim astDTR As Single, astDTG As Single, astDTB As Single
    Dim astDDist As Single, astDFade As Single
    Dim astDSX As Single, astDSY As Single, astDSW As Single
    Dim astDR2D As Integer, astDR2DYY As Integer, astDR2DXW As Integer
    Dim astDBC As Long

    For astDJ = 1 To MAX_ASTEROIDS
        If asteroids(astDJ).active Then
            If asteroids(astDJ).px > cam.POS.x Then
                astDDist = asteroids(astDJ).px - player.px
                If astDDist > 300 Then GoTo astDSkip
                Dim astDTint As Integer : astDTint = asteroids(astDJ).strafeCool Mod 10
                Select Case astDTint
                Case 0 : astDTR = 1.00 : astDTG = 0.84 : astDTB = 0.54
                Case 1 : astDTR = 1.00 : astDTG = 0.62 : astDTB = 0.38
                Case 2 : astDTR = 0.72 : astDTG = 0.44 : astDTB = 0.26
                Case 3 : astDTR = 0.82 : astDTG = 0.82 : astDTB = 0.82
                Case 4 : astDTR = 0.56 : astDTG = 0.56 : astDTB = 0.62
                Case Else : astDTR = 1.00 : astDTG = 0.50 : astDTB = 0.32
                End Select
                If astDDist > 80 Then
                    ' mid/far: 2D projected blob — zero polygon cost
                    astDFade = 1.0 - (astDDist - 80) / 220
                    If astDFade < 0.0 Then astDFade = 0.0
                    astDSX = asteroids(astDJ).px * vpMat.m(0,0) + asteroids(astDJ).py * vpMat.m(0,1) + asteroids(astDJ).pz * vpMat.m(0,2) + vpMat.m(0,3)
                    astDSY = asteroids(astDJ).px * vpMat.m(1,0) + asteroids(astDJ).py * vpMat.m(1,1) + asteroids(astDJ).pz * vpMat.m(1,2) + vpMat.m(1,3)
                    astDSW = asteroids(astDJ).px * vpMat.m(3,0) + asteroids(astDJ).py * vpMat.m(3,1) + asteroids(astDJ).pz * vpMat.m(3,2) + vpMat.m(3,3)
                    If astDSW > 0.0001 Then
                        astDSX = (astDSX / astDSW + 1.0) * scrW * 0.5
                        astDSY = (1.0 - astDSY / astDSW) * scrH * 0.5
                        If astDSX >= 0 And astDSX < scrW And astDSY >= 0 And astDSY < scrH Then
                            ' screen radius using FOV factor (72° → f≈1.376) and avg asteroid radius 0.62
                            astDR2D = Int(asteroids(astDJ).scl * 0.853 * scrH * 0.5 / astDDist + 0.5)
                            If astDR2D < 1 Then astDR2D = 1
                            If astDR2D > 12 Then astDR2D = 12
                            astDBC = _RGB(Int(astDTR * astDFade * 160), Int(astDTG * astDFade * 128), Int(astDTB * astDFade * 100))
                            If astDR2D <= 1 Then
                                PSet (Int(astDSX), Int(astDSY)), astDBC
                            Else
                                For astDR2DYY = -astDR2D To astDR2D
                                    astDR2DXW = Int(Sqr(astDR2D * astDR2D - astDR2DYY * astDR2DYY) + 0.5)
                                    Line (Int(astDSX) - astDR2DXW, Int(astDSY) + astDR2DYY)-(Int(astDSX) + astDR2DXW, Int(astDSY) + astDR2DYY), astDBC
                                Next astDR2DYY
                            End If
                        End If
                    End If
                Else
                    ' close: full 3D mesh
                    pPos.x = asteroids(astDJ).px : pPos.y = asteroids(astDJ).py : pPos.z = asteroids(astDJ).pz
                    pRot.x = asteroids(astDJ).rx : pRot.y = asteroids(astDJ).ry : pRot.z = asteroids(astDJ).rz
                    E3D_BuildObjectMat pPos, pRot, asteroids(astDJ).scl, objMat
                    E3D_SceneAddMeshLitTinted meshLib(asteroids(astDJ).meshIdx), objMat, cam.POS, tt, lightDir, astDTR, astDTG, astDTB
                End If
                astDSkip:
            End If
        End If
    Next astDJ
End Sub

' Intercepts (#433, intercept.bas; tuning waves.ini icpt_* for the stage, levelNum).

' Rock i's hit radius (#569): its shape's (AST_HitR!) at its scale. The collisions in
' ASTEROIDS_Update and the rings' prediction (ASTEROIDS_Intercept) both test it against the ship's box.
Function ASTEROIDS_HitR! (ashrI As Integer)
    ASTEROIDS_HitR! = AST_HitR!(boxLib(asteroids(ashrI).meshIdx).hx, boxLib(asteroids(ashrI).meshIdx).hy, boxLib(asteroids(ashrI).meshIdx).hz, asteroids(ashrI).scl)
End Function

' Rock i's crossing of the ship's plane within the stage's icpt_secs (ICPT_Rock): frames until it
' (-1: none), where it crosses (cy, cz), -1 in hit when, with no further input, it will touch the
' ship (the test ASTEROIDS_Update makes), and frames until it first does (touch, -1: never). Reads only.
Sub ASTEROIDS_Intercept (asiI As Integer, asiFr As Single, asiCY As Single, asiCZ As Single, asiHit As Integer, asiTouch As Single)
    Dim asiPull As Single
    asiFr = -1 : asiHit = 0 : asiTouch = -1
    If asteroids(asiI).active = 0 Then Exit Sub
    If levelType = LEVEL_COMBAT Then asiPull = AST_PULL
    ICPT_Rock asteroids(asiI).px - player.px, asteroids(asiI).vx, asteroids(asiI).py, asteroids(asiI).pz, asteroids(asiI).vy, asteroids(asiI).vz, _
              ASTEROIDS_HitR!(asiI), (asteroids(asiI).strafeCool >= 10), player.py, player.pz, playerVY, playerVZ, PLAYER_ACCEL, asiPull, AST_PULL_X, _
              ICPT_Get!(ICPT_K_SECS, levelNum) * 60, boxLib(MESH_PLAYER).hx, boxLib(MESH_PLAYER).hy, boxLib(MESH_PLAYER).hz, asiFr, asiCY, asiCZ, asiHit, asiTouch
End Sub

' The impact warning's query: how many rocks, with no further input, will touch the ship within
' asnW frames (crossing within the stage's icpt_secs). Reads only, whether or not the rings are drawn.
Function ASTEROIDS_ImpactCount% (asnW As Single)
    Dim asnI As Integer, asnFr As Single, asnY As Single, asnZ As Single, asnHit As Integer, asnT As Single, asnN As Integer
    For asnI = 1 To MAX_ASTEROIDS
        ASTEROIDS_Intercept asnI, asnFr, asnY, asnZ, asnHit, asnT
        If asnHit And asnT <= asnW Then asnN = asnN + 1
    Next asnI
    ASTEROIDS_ImpactCount% = asnN
End Function

' The rings, on the play layer after the overlay, on every level but the slingshot (it rings its own
' debris): every rock on course to hit, the soonest first, then the soonest misses crossing within
' icpt_miss_r of the ship while there are fewer than icpt_max rings. Reads only.
Sub ASTEROIDS_DrawIntercepts
    Dim asdI As Integer, asdK As Integer, asdW As Single, asdF As Single, asdRN As Single, asdRF As Single
    Dim asdKey(1 To MAX_ASTEROIDS) As Single, asdFr(1 To MAX_ASTEROIDS) As Single, asdY(1 To MAX_ASTEROIDS) As Single, asdZ(1 To MAX_ASTEROIDS) As Single, asdHit(1 To MAX_ASTEROIDS) As Integer, asdT As Single
    If gameState <> GS_PLAYING Or levelType = LEVEL_SLINGSHOT Then Exit Sub
    If ICPT_Get!(ICPT_K_ON, levelNum) = 0 Then Exit Sub
    asdW = ICPT_Get!(ICPT_K_SECS, levelNum) * 60
    For asdI = 1 To MAX_ASTEROIDS
        ASTEROIDS_Intercept asdI, asdFr(asdI), asdY(asdI), asdZ(asdI), asdHit(asdI), asdT
        asdKey(asdI) = ICPT_RankKey!(asdFr(asdI), asdHit(asdI), ICPT_Hits%(asdY(asdI), asdZ(asdI), player.py, player.pz, ICPT_Get!(ICPT_K_MISSR, levelNum)), asdW)
    Next asdI
    _Dest backBuffer
    asdRN = ICPT_Get!(ICPT_K_RNEAR, levelNum) : asdRF = ICPT_Get!(ICPT_K_RFAR, levelNum)
    For asdK = 1 To MAX_ASTEROIDS
        asdI = ICPT_Soonest%(asdKey(), MAX_ASTEROIDS)
        If asdI = 0 Then Exit For
        If asdHit(asdI) = 0 And asdK > ICPT_Get!(ICPT_K_MAX, levelNum) Then Exit For
        asdF = ICPT_RingFrac!(asdFr(asdI), asdW)
        COMBAT_InterceptRing player.px, asdY(asdI), asdZ(asdI), (asdRN + (asdRF - asdRN) * asdF) * asteroids(asdI).scl, asdF, asdHit(asdI)
        asdKey(asdI) = -1
    Next asdK
End Sub

' The asteroid field's idle watch, once a frame: a ship that has not manoeuvred for 40 frames, with
' no rock close ahead of it, gets the next pattern centred on it (astForceTarget, WAVE_SpawnAsteroidField).
Sub ASTEROIDS_IdleWatch
    Dim asiwI As Integer, asiwNear As Integer
    If isManeuver Then
        astIdleTimer = 0
    ElseIf astIdleTimer < 9999 Then
        astIdleTimer = astIdleTimer + 1
    End If
    If astIdleTimer > 40 Then
        For asiwI = 1 To MAX_ASTEROIDS
            If asteroids(asiwI).active Then
                If asteroids(asiwI).px > player.px And asteroids(asiwI).px < player.px + 35 Then
                    If Abs(asteroids(asiwI).py - player.py) < 5 And Abs(asteroids(asiwI).pz - player.pz) < 5 Then asiwNear = -1
                End If
            End If
        Next asiwI
        If asiwNear = 0 Then astForceTarget = -1
    End If
End Sub

' Aims rock i, just spawned, at the ship (#578): its drift is set so that it crosses the ship's plane
' where the ship, with no further input, will be then (ICPT_Aim). A rock that would cross sooner
' than icpt_secs is moved back so it does not, so its red ring always shows for the full horizon.
Sub ASTEROIDS_Aim (asaI As Integer)
    Dim asaN As Single, asaMin As Single
    asaMin = ICPT_Get!(ICPT_K_SECS, levelNum) * 60 + 1
    asaN = ICPT_CrossFrames!(asteroids(asaI).px - player.px, asteroids(asaI).vx)
    If asaN < asaMin Then
        asteroids(asaI).px = player.px - asteroids(asaI).vx * asaMin
        asaN = asaMin
    End If
    ICPT_Aim CLng(asaN), PLAYER_ACCEL, player.py, player.pz, playerVY, playerVZ, asteroids(asaI).py, asteroids(asaI).pz, asteroids(asaI).vy, asteroids(asaI).vz
End Sub
