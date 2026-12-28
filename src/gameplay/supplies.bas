' supplies.bas -- fuel and shields bought by the amount at the dock (#277)
'
' Prices come from assets/config/economy.ini (see the comments there), the next level's fuel from
' the level cost calculator (levelcost.bas). Fuel costs fuel_price x the dock's fuel_mult (the
' blockade surcharge, rising every chapter); shields cost a flat shield_price per point. No rendering or input here, so tests
' drive it directly:
'   ok = SUP_Load%                 read the prices (after CFG_Parse$ of economy.ini); 0 + supLoadErr
'   m = SUP_Mult!(chapter)         fuel surcharge at the dock after chapter (1 = no surcharge)
'   u = SUP_UnitPrice!(kind, ch)   credits per unit (SUP_FUEL / SUP_SHIELD)
'   c = SUP_Cost&(kind, n, ch)     credits for n units, rounded to the nearest credit
'   n = SUP_Missing%(kind)         units until full
'   n = SUP_MaxAffordable%(kind, ch)   most units the credits buy, at most the missing ones
'   n = SUP_Step%(kind)            LEFT / RIGHT step: supply_step_pct of the capacity
'   r = SUP_Buy%(kind, n, ch)      SUP_OK / SUP_NOFUNDS / SUP_FULL; buys at most what's missing
' The advice, which never stops a launch, and the gate, which does (#592):
'   f = SUP_LegNeed!               the quote: fuel advised for the next level (may pass the tank)
'   f = SUP_LegReach!              ...of which the tank can hold: min(quote, fuelMax)
'   o = SUP_OverTank%              -1 when the quote is more than the tank holds
'   w = SUP_Low%                   -1 when the tank holds less than the quote: LAUNCH warns
'   f = SUP_LegGate!               the least fuel to launch with: min(level's minimum, fuelMax)
'   s = SUP_Stranded%              -1 when even all the fuel the credits buy won't reach SUP_LegGate!
'   n = SUP_Short%                 whole units the tank is short of SUP_LegGate! (0 when it reaches it)
'   c = SUP_GapCredits&            credits missing for the fuel that reaches SUP_LegGate!, 0 unless stranded
' Local variable prefix: sup*

Const SUP_FUEL    = 1
Const SUP_SHIELD  = 2
Const SUP_OK      = 0
Const SUP_NOFUNDS = 1
Const SUP_FULL    = 2
Const SUP_MAX_CH  = 16

Dim Shared supFuelPrice As Single, supShieldPrice As Single, supStepPct As Single
Dim Shared supMult(1 To SUP_MAX_CH) As Single, supMultCnt As Integer
Dim Shared supMargin As Single, supBossSecs As Single
Dim Shared supBossHpMult As Single : supBossHpMult = 1
Dim Shared supLoadErr As String

Function SUP_Load%
    Dim suplV(1 To SUP_MAX_CH) As String, suplI As Integer
    SUP_Load% = 0
    supLoadErr = ""
    supFuelPrice = Val(CFG_Get$(cfgEconomy, "fuel_price"))
    supShieldPrice = Val(CFG_Get$(cfgEconomy, "shield_price"))
    supStepPct = Val(CFG_Get$(cfgEconomy, "supply_step_pct"))
    supMargin = Val(CFG_Get$(cfgEconomy, "fuel_margin"))
    supBossSecs = Val(CFG_Get$(cfgEconomy, "fuel_boss_secs"))
    If supMargin < 1 Then supLoadErr = "config/economy.ini needs fuel_margin 1 or more" : Exit Function
    If supBossSecs <= 0 Then supLoadErr = "config/economy.ini needs fuel_boss_secs above 0" : Exit Function
    supBossHpMult = DLV_M!("boss_hp")
    supBossSecs = supBossSecs * supBossHpMult
    UPG_Split CFG_Get$(cfgEconomy, "fuel_mult"), ",", suplV(), supMultCnt
    If supFuelPrice <= 0 Or supShieldPrice <= 0 Then supLoadErr = "config/economy.ini needs fuel_price and shield_price above 0" : Exit Function
    supFuelPrice = supFuelPrice * DLV_M!("fuel_price")
    supShieldPrice = supShieldPrice * DLV_M!("shield_price")
    If supStepPct <= 0 Then supLoadErr = "config/economy.ini needs supply_step_pct above 0" : Exit Function
    If supMultCnt < 1 Then supLoadErr = "config/economy.ini has no fuel_mult" : Exit Function
    For suplI = 1 To supMultCnt
        supMult(suplI) = Val(suplV(suplI))
        If supMult(suplI) <= 0 Then supLoadErr = "config/economy.ini fuel_mult: every value above 0" : Exit Function
    Next suplI
    SUP_Load% = -1
End Function

Function SUP_Mult! (supmCh As Integer)
    Dim supmI As Integer
    supmI = supmCh
    If supmI < 1 Then supmI = 1
    If supmI > supMultCnt Then supmI = supMultCnt
    If supmI < 1 Then SUP_Mult! = 1 : Exit Function
    SUP_Mult! = supMult(supmI)
End Function

Function SUP_UnitPrice! (supuKind As Integer, supuCh As Integer)
    If supuKind = SUP_FUEL Then SUP_UnitPrice! = supFuelPrice * SUP_Mult!(supuCh) Else SUP_UnitPrice! = supShieldPrice
End Function

Function SUP_Cost& (supcKind As Integer, supcN As Integer, supcCh As Integer)
    If supcN <= 0 Then SUP_Cost& = 0 : Exit Function
    SUP_Cost& = Int(supcN * SUP_UnitPrice!(supcKind, supcCh) + 0.5)
End Function

' Rounded up, so a tank at 71.9 of 100 is 29 units short and buying them fills it.
Function SUP_Missing% (supmsKind As Integer)
    Dim supmsGap As Single
    If supmsKind = SUP_FUEL Then supmsGap = fuelMax - fuelLevel Else supmsGap = shieldMax - lives
    If supmsGap <= 0.001 Then SUP_Missing% = 0 : Exit Function
    SUP_Missing% = -Int(-(supmsGap - 0.001))
End Function

Function SUP_MaxAffordable% (supaKind As Integer, supaCh As Integer)
    Dim supaN As Long, supaMiss As Integer
    supaMiss = SUP_Missing%(supaKind)
    supaN = Int(credits / SUP_UnitPrice!(supaKind, supaCh))
    If supaN > supaMiss Then supaN = supaMiss
    If supaN < 0 Then supaN = 0
    ' rounding to whole credits can make one more or one fewer unit fit
    Do While supaN < supaMiss
        If SUP_Cost&(supaKind, supaN + 1, supaCh) > credits Then Exit Do
        supaN = supaN + 1
    Loop
    Do While supaN > 0
        If SUP_Cost&(supaKind, supaN, supaCh) <= credits Then Exit Do
        supaN = supaN - 1
    Loop
    SUP_MaxAffordable% = supaN
End Function

Function SUP_Step% (supsKind As Integer)
    Dim supsCap As Single, supsN As Integer
    If supsKind = SUP_FUEL Then supsCap = fuelMax Else supsCap = shieldMax
    supsN = Int(supsCap * supStepPct / 100 + 0.5)
    If supsN < 1 Then supsN = 1
    SUP_Step% = supsN
End Function

Function SUP_Buy% (supbKind As Integer, supbN As Integer, supbCh As Integer)
    Dim supbMiss As Integer, supbAmt As Integer, supbCost As Long
    supbMiss = SUP_Missing%(supbKind)
    If supbMiss = 0 Then SUP_Buy% = SUP_FULL : Exit Function
    supbAmt = supbN
    If supbAmt > supbMiss Then supbAmt = supbMiss
    If supbAmt < 1 Then SUP_Buy% = SUP_NOFUNDS : Exit Function
    supbCost = SUP_Cost&(supbKind, supbAmt, supbCh)
    If supbCost > credits Then SUP_Buy% = SUP_NOFUNDS : Exit Function
    credits = credits - supbCost
    creditsSpent = creditsSpent + supbCost
    If supbKind = SUP_FUEL Then
        fuelLevel = fuelLevel + supbAmt
        If fuelLevel > fuelMax Then fuelLevel = fuelMax
        fuelStranded = 0
        TELEM_FuelBought supbAmt, supbCost, SUP_UnitPrice!(SUP_FUEL, supbCh), SUP_Mult!(supbCh), supbCh
    Else
        lives = lives + supbAmt
        If lives > shieldMax Then lives = shieldMax
        TELEM_ShieldBought supbAmt, supbCost, supbCh
    End If
    SUP_Buy% = SUP_OK
End Function

' Fuel advised for the level after this dock (LVC_Quote!): the typical need plus the margin, 0 when
' there is none. Never capped at the tank (SUP_LegReach! is what the tank can take).
Function SUP_LegNeed!
    SUP_LegNeed! = LVC_Quote!(levelNum + 1)
End Function

' The part of the quote the tank can hold: min(quote, fuelMax).
Function SUP_LegReach!
    Dim suprNeed As Single
    suprNeed = SUP_LegNeed!
    If suprNeed > fuelMax Then suprNeed = fuelMax
    SUP_LegReach! = suprNeed
End Function

' -1 when the quote is more than the tank holds.
Function SUP_OverTank%
    SUP_OverTank% = (SUP_LegNeed! > fuelMax)
End Function

' The least fuel to launch with: below the level's minimum (every enemy shot down at once, no
' steering) running dry on the way is all but certain. At most the tank, so a full one always launches.
Function SUP_LegGate!
    Dim supgF As Single
    supgF = LVC_Least!(levelNum + 1)
    If supgF > fuelMax Then supgF = fuelMax
    SUP_LegGate! = supgF
End Function

' -1 when the tank holds less than the quote. A warning only; god mode and the tutorial have none.
Function SUP_Low%
    SUP_Low% = 0
    If godMode Or tutorialRun Then Exit Function
    If fuelLevel < SUP_LegNeed! - 0.001 Then SUP_Low% = -1
End Function

' Stranded only when the credits can't even fill to the gate.
Function SUP_Stranded%
    Dim supsdNeed As Single, supsdCan As Integer
    SUP_Stranded% = 0
    If godMode Or tutorialRun Then Exit Function
    supsdNeed = SUP_LegGate!
    If supsdNeed <= 0 Then Exit Function
    supsdCan = SUP_MaxAffordable%(SUP_FUEL, levelNum)
    If fuelLevel + supsdCan < supsdNeed Then SUP_Stranded% = -1
End Function

' Whole units the tank is short of the gate (#497), rounded up like SUP_Missing%, so buying them
' reaches it; 0 when the tank already reaches it, and under the same exemptions as SUP_Stranded%
' (god mode, the tutorial, no jump ahead).
Function SUP_Short%
    Dim supshGap As Single
    SUP_Short% = 0
    If godMode Or tutorialRun Then Exit Function
    supshGap = SUP_LegGate! - fuelLevel
    If supshGap <= 0.001 Then Exit Function
    SUP_Short% = -Int(-(supshGap - 0.001))
End Function

' What a stranded pilot's shift has to cover (#611): with it, SUP_Stranded% is 0.
Function SUP_GapCredits&
    SUP_GapCredits& = 0
    If SUP_Stranded% Then SUP_GapCredits& = SUP_Cost&(SUP_FUEL, SUP_Short%, levelNum) - credits
End Function
